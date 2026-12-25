#!/usr/bin/env python3
"""This month's events for the Calendar widget.

Reads the calendars of GNOME's calendar service (evolution-data-server), which also does the signing in and the syncing:
every calendar added in GNOME Online Accounts, GNOME Calendar or Evolution (iCloud, Google, Nextcloud, local ...) is there.
Read only: nothing is ever written to a calendar.

Keeps running while a Calendar widget is on the desktop, and prints one line of JSON at the start and after every change:
    {"month": "2026-12", "days": {"25": [{"t": title, "c": "#rrggbb", "a": all day, "s": start, "e": end}, ...]}}
s / e are minutes since midnight, or -1 when the event began before / goes on after that day.
Exits with status 3 when the calendar service or its Python bindings are not installed.
"""
import ctypes
import json
import os
import re
import signal
import sys
import time
from datetime import date, datetime, timedelta

try:
    import gi
    gi.require_version("ECal", "2.0")
    gi.require_version("EDataServer", "1.2")
    gi.require_version("ICalGLib", "3.0")
    from gi.repository import ECal, EDataServer, Gio, GLib, GObject, ICalGLib
except (ImportError, ValueError) as err:
    print("calendar events are off:", err, file=sys.stderr)
    sys.exit(3)

DEFAULT_COLOR = "#0A84FF"
NO_WAIT = 0xFFFFFFFF          # -1: do not wait for the server, the events of the last sync are there already
OPEN_WAIT = 3                 # seconds
SYNC_EVERY = 10 * 60          # seconds; the service's own default is 30 or 60 minutes
CALENDAR = EDataServer.SOURCE_EXTENSION_CALENDAR


def month_range():
    first = date.today().replace(day=1)
    return first, (first + timedelta(days=32)).replace(day=1)


def midnight(day):
    return int(datetime(day.year, day.month, day.day).timestamp())


def timezone_file():
    return os.path.realpath("/etc/localtime")


class Watcher:
    def __init__(self):
        self.first, self.end = month_range()
        self.tzfile = timezone_file()
        self.zone = ECal.util_get_system_timezone() or ICalGLib.Timezone.get_utc_timezone()
        self.clients = {}       # source uid -> client (None while it is being opened)
        self.views = {}         # source uid -> live view
        self.pending = 0
        self.wait_until = 0     # see publish()
        self.printed = None
        self.last_sync = time.time()                          # opening the calendars syncs them
        self.registry = EDataServer.SourceRegistry.new_sync(None)
        for name in ("source-added", "source-removed", "source-changed", "source-enabled", "source-disabled"):
            self.registry.connect(name, lambda *_: (self.reconcile(), self.changed()))
        self.reconcile()
        self.changed()                                        # no calendars at all: say so
        GLib.timeout_add_seconds(60, self.tick)
        self.network = Gio.NetworkMonitor.get_default()
        self.online = self.network.get_network_available()
        self.network.connect("network-changed", self.network_changed)

    # ── which calendars ──
    def shown(self):
        """The calendars that are switched on and ticked in the calendar app."""
        return {s.get_uid(): s for s in self.registry.list_sources(CALENDAR)
                if self.registry.check_enabled(s) and s.get_extension(CALENDAR).get_selected()}

    def reconcile(self):
        shown = self.shown()
        for uid in [u for u in self.clients if u not in shown]:
            self.drop(uid)
            self.changed()
        for uid, source in shown.items():
            if uid not in self.clients:
                self.clients[uid] = None
                self.wait_until = time.monotonic() + OPEN_WAIT
                ECal.Client.connect(source, ECal.ClientSourceType.EVENTS, NO_WAIT, None, self.opened, uid)

    def drop(self, uid):
        self.clients.pop(uid, None)
        self.views.pop(uid, None)

    def opened(self, _source, result, uid):
        try:
            client = ECal.Client.connect_finish(result)
        except GLib.Error as err:           # offline, wrong password ...: tick() tries again
            print("calendar not opened:", err.message, file=sys.stderr)
            self.drop(uid)
            self.changed()
            return
        if uid not in self.clients:         # switched off in the meantime
            return
        self.clients[uid] = client
        client.set_default_timezone(self.zone)
        # (ECal.Client.connect is the function that opens a calendar, so name the signal one)
        GObject.Object.connect(client, "backend-died", lambda *_: (self.drop(uid), self.changed()))
        span = '(occur-in-time-range? (make-time "%s") (make-time "%s"))' % tuple(
            time.strftime("%Y%m%dT%H%M%SZ", time.gmtime(midnight(d))) for d in (self.first, self.end))
        client.get_view(span, None, self.view_ready, uid)
        self.changed()

    def view_ready(self, client, result, uid):
        try:
            _ok, view = client.get_view_finish(result)
        except GLib.Error as err:
            print("calendar not watched:", err.message, file=sys.stderr)
            return
        if self.clients.get(uid) is not client:
            return
        self.views[uid] = view
        for name in ("objects-added", "objects-modified", "objects-removed"):
            view.connect(name, lambda *_: self.changed())
        view.start()

    # ── the events ──
    def changed(self):
        if self.pending:
            GLib.source_remove(self.pending)
        self.pending = GLib.timeout_add(300, self.publish)

    def publish(self):
        self.pending = 0
        # calendars open one after the other: wait a moment for all of them instead of showing half of the events first,
        # but not for long, one that does not answer must not hide the others
        if None in self.clients.values() and time.monotonic() < self.wait_until:
            self.changed()
            return False
        days = {}
        shown = self.shown()
        for uid, client in list(self.clients.items()):
            if client is None or uid not in shown:
                continue
            color = shown[uid].get_extension(CALENDAR).get_color() or ""
            color = color if re.fullmatch(r"#[0-9a-fA-F]{6}", color) else DEFAULT_COLOR
            client.generate_instances_sync(midnight(self.first), midnight(self.end), None, self.instance, (days, color))
        for day, items in days.items():
            items.sort(key=lambda i: (not i["a"], i["s"], i["e"] if i["e"] >= 0 else 1440, i["t"]))
            days[day] = self.once(items)
        line = json.dumps({"month": self.first.strftime("%Y-%m"), "days": days}, ensure_ascii=False, sort_keys=True)
        if line != self.printed:
            self.printed = line
            print(line, flush=True)
        return False

    @staticmethod
    def once(items):
        """An event kept in two calendars (iCloud and Google, say) is listed once: same title, same time."""
        seen = {}
        for i in items:
            seen.setdefault((" ".join(i["t"].split()).casefold(), i["a"], i["s"], i["e"]), i)
        return list(seen.values())

    def seconds(self, when):
        zone = ICalGLib.Timezone.get_utc_timezone() if when.is_utc() else (when.get_timezone() or self.zone)
        return when.as_timet_with_zone(zone)

    def instance(self, comp, start, end, data, *_):
        days, color = data
        if comp.get_status() == ICalGLib.PropertyStatus.CANCELLED:
            return True
        title = (comp.get_summary() or "").strip()
        if start.is_date():
            begin = date(start.get_year(), start.get_month(), start.get_day())
            stop = date(end.get_year(), end.get_month(), end.get_day()) if end.is_date() else begin
            last = max(begin, stop - timedelta(days=1))       # the end day is not part of the event
            span = None
        else:
            t0 = self.seconds(start)
            t1 = max(t0, self.seconds(end))
            begin = date.fromtimestamp(t0)
            last = date.fromtimestamp(max(t0, t1 - 1))        # until midnight = not on the next day
            span = (t0, t1)
        day = max(begin, self.first)
        while day <= last and day < self.end:
            item = {"t": title, "c": color, "a": True, "s": -1, "e": -1}
            if span:
                if day == begin:
                    item["s"] = self.minutes(span[0])
                if day == last:
                    item["e"] = self.minutes(span[1]) if date.fromtimestamp(span[1]) == day else 1440
                item["a"] = item["s"] < 0 and item["e"] < 0
            days.setdefault(str(day.day), []).append(item)
            day += timedelta(days=1)
        return True

    @staticmethod
    def minutes(stamp):
        t = datetime.fromtimestamp(stamp)
        return t.hour * 60 + t.minute

    # ── syncing ──
    def sync(self):
        """Ask the servers what is new. Cheap when nothing is: one small request per calendar. The service skips it while a
        sync is running already and in Power Saver mode."""
        if self.online:
            self.last_sync = time.time()
            for client in self.clients.values():
                if client is not None and client.check_refresh_supported():
                    client.refresh(None, self.synced)
        return False

    @staticmethod
    def synced(client, result):
        try:
            client.refresh_finish(result)
        except GLib.Error:                                    # not reachable: the next one will do
            pass

    def network_changed(self, _monitor, available):
        if available and not self.online:
            GLib.timeout_add_seconds(5, self.sync)            # back online
            GLib.timeout_add_seconds(30, self.sync)           # once more, the first can be too early (DNS, VPN)
        self.online = available

    # ── once a minute ──
    def tick(self):
        if month_range()[0] != self.first or timezone_file() != self.tzfile:
            os.execv(sys.executable, [sys.executable, os.path.abspath(__file__)])     # new month / time zone: start over
        if time.time() - self.last_sync >= SYNC_EVERY:         # wall clock: also due after a long sleep
            self.sync()
        self.reconcile()                                      # also retries calendars that could not be opened
        return True


def main():
    signal.signal(signal.SIGINT, signal.SIG_DFL)
    signal.signal(signal.SIGTERM, signal.SIG_DFL)
    ctypes.CDLL(None).prctl(1, signal.SIGTERM)                # PR_SET_PDEATHSIG: end together with the shell
    try:
        watcher = Watcher()
    except GLib.Error as err:
        print("calendar events are off:", err.message, file=sys.stderr)
        # the bindings are installed but the service is not
        sys.exit(3 if err.matches(GLib.quark_from_string("g-dbus-error-quark"), 2) else 1)
    GLib.MainLoop().run()
    return watcher


if __name__ == "__main__":
    main()
