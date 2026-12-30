#!/usr/bin/env python3
"""Feeds the clock panel. Prints one line of JSON per answer. Only the city and the prayer times are kept on disk.

day.py weather                   the forecast, from open-meteo.com (it only gets the city's rough position)
day.py events 2026-12            the events of that month and the days around it, from the system's calendars
day.py mail                      unread inbox mail of the Google account in Settings > Online Accounts
day.py watch                     the same, again each time the inbox changes
day.py prayers 2026-12           prayer times in the city for that month and the next, from aladhan.com
day.py place "Lisbon"            the same as "city": "Lisbon" in settings.json: for the weather, and the prayers if they are on
"""
import calendar, ctypes, datetime as dt, email, email.header, email.utils, imaplib, json, os, pathlib, re, signal, sys, time, urllib.parse, urllib.request

CACHE = pathlib.Path.home() / ".cache/cu29"
CHOICES = pathlib.Path.home() / ".config/cu29/settings.json"
PLACE = CACHE / "place.json"      # where that city is
MAILS = 12
PAUSE = 3         # seconds before connecting again
CHANGE = ("EXISTS", "EXPUNGE", "FETCH")
WAIT = 25         # seconds of waiting before asking Gmail if the line is alive
TIMES = CACHE / "mail-times.log"


def out(kind, **data):
    print(json.dumps({"kind": kind, **data}, ensure_ascii=False), flush=True)


def get(url, **query):
    with urllib.request.urlopen(url + "?" + urllib.parse.urlencode(query), timeout=12) as r:
        return json.load(r)


# ----------------------------------------------------------------- weather
def choice(name):
    """One of your choices in settings.json, or None."""
    try:
        return json.loads(CHOICES.read_text()).get(name)
    except (OSError, ValueError, AttributeError):
        return None


def place():
    """The city in settings.json, or the city of the time zone. Never looks up where the computer is."""
    city = str(choice("city") or "").strip()
    return find(city) if city else zone_place()


def find(city):
    """Where the city is. Asked once, then kept."""
    try:
        kept = json.loads(PLACE.read_text())
        if kept["asked"] == city:
            return kept
    except (OSError, ValueError, KeyError, TypeError):
        pass
    found = get("https://geocoding-api.open-meteo.com/v1/search", name=city, count=1).get("results")
    f = found[0] if found else None
    # A name nobody knows: the time zone's city, whose name the panel shows.
    p = {"name": f["name"], "country": f.get("country", ""), "lat": round(f["latitude"], 2), "lon": round(f["longitude"], 2)} if f else zone_place()
    PLACE.parent.mkdir(parents=True, exist_ok=True)
    new = PLACE.with_suffix(f".{os.getpid()}")
    new.write_text(json.dumps({"asked": city, "known": bool(f), **p}))
    new.replace(PLACE)
    return {"known": bool(f), **p}


def zone_place():
    zone = os.path.realpath("/etc/localtime").split("zoneinfo/")[-1]
    for line in open("/usr/share/zoneinfo/zone.tab"):
        f = line.rstrip("\n").split("\t")
        if len(f) > 2 and f[2] == zone:
            def deg(s):
                n = s[1:]
                d, rest = (n[:2], n[2:]) if len(n) in (4, 6) else (n[:3], n[3:])
                return (-1 if s[0] == "-" else 1) * (int(d) + int(rest[:2]) / 60)
            lat, lon = re.match(r"([+-]\d+)([+-]\d+)", f[1]).groups()
            lands = dict(l.rstrip("\n").split("\t")[:2] for l in open("/usr/share/zoneinfo/iso3166.tab") if l[0] != "#")
            return {"name": zone.split("/")[-1].replace("_", " "), "country": lands.get(f[0], ""), "lat": round(deg(lat), 2), "lon": round(deg(lon), 2)}
    raise LookupError("no city known")


def set_place(name):
    p = find(name.strip()) if name.strip() else zone_place()
    if not p.get("known", True):
        sys.exit(f"No city called {name}")
    try:
        now = json.loads(CHOICES.read_text())
    except FileNotFoundError:
        now = {}
    now["city"] = name.strip()
    CHOICES.parent.mkdir(parents=True, exist_ok=True)
    CHOICES.write_text(json.dumps(now, indent=2, ensure_ascii=False) + "\n")
    print(f"The city is now {p['name']}, {p['country']}")


def sky(code, day=True):
    """WMO weather code -> (words, icon)"""
    if code == 0: return "Clear", "sun" if day else "moon"
    if code in (1, 2): return "Partly cloudy" if code == 2 else "Mostly clear", "cloudSun" if day else "cloudMoon"
    if code == 3: return "Cloudy", "cloud"
    if code in (45, 48): return "Fog", "fog"
    if code in (51, 53, 55, 56, 57): return "Drizzle", "rain"
    if code in (61, 63, 65, 66, 67, 80, 81, 82): return "Heavy rain" if code in (65, 82) else "Rain", "rain"
    if code in (71, 73, 75, 77, 85, 86): return "Snow", "snow"
    if code >= 95: return "Thunderstorm", "storm"
    return "", "cloud"


def weather():
    p = place()
    d = get("https://api.open-meteo.com/v1/forecast", latitude=p["lat"], longitude=p["lon"], timezone="auto", forecast_days=5,
            current="temperature_2m,apparent_temperature,weather_code,is_day", daily="weather_code,temperature_2m_max,temperature_2m_min")
    now, days = d["current"], d["daily"]
    words, icon = sky(now["weather_code"], bool(now["is_day"]))
    out("weather", place=p["name"], country=p.get("country", ""), now=round(now["temperature_2m"]), feels=round(now["apparent_temperature"]), words=words, icon=icon,
        days=[{"date": t, "icon": sky(c)[1], "words": sky(c)[0], "high": round(h), "low": round(l)}
              for t, c, h, l in zip(days["time"], days["weather_code"], days["temperature_2m_max"], days["temperature_2m_min"])])


# ----------------------------------------------------------------- prayers
def prayers(month):
    """For the same city as the weather, in the laptop's time. The service picks the method of the country,
    unless "prayerMethod" in settings.json has the number of another one (aladhan.com/calculation-methods). Months are kept, so this works offline."""
    p = place()
    where = {"latitude": p["lat"], "longitude": p["lon"]}
    method = choice("prayerMethod")
    if method is not None: where["method"] = int(method)
    mark = f"{p['lat']}_{p['lon']}" + ("" if method is None else f"_{int(method)}")
    zone = os.path.realpath("/etc/localtime").split("zoneinfo/")[-1]
    mark += "_" + zone.replace("/", "-")        # another time zone: other times on the clock
    y, m = map(int, month.split("-"))
    days = {}
    for y, m in ((y, m), (y + m // 12, m % 12 + 1)):
        kept = CACHE / f"prayers-{mark}-{y}-{m:02}.json"
        try:
            got = json.loads(kept.read_text())
        except (OSError, ValueError):
            try:
                data = get(f"https://api.aladhan.com/v1/calendar/{y}/{m}", **where, timezonestring=zone)["data"]
            except OSError:
                if days: break          # this month is enough while offline
                raise
            got = {"-".join(reversed(d["date"]["gregorian"]["date"].split("-"))):
                   {"times": [d["timings"][n][:5] for n in ("Fajr", "Dhuhr", "Asr", "Maghrib", "Isha")],
                    "hijri": f"{int(d['date']['hijri']['day'])} {HIJRI[d['date']['hijri']['month']['number'] - 1]} {d['date']['hijri']['year']}"} for d in data}
            CACHE.mkdir(parents=True, exist_ok=True)
            kept.write_text(json.dumps(got))
        days.update(got)
    out("prayers", days=days)


HIJRI = ["Muharram", "Safar", "Rabi al-Awwal", "Rabi al-Thani", "Jumada al-Ula", "Jumada al-Akhira", "Rajab", "Shaban", "Ramadan", "Shawwal", "Dhul Qadah", "Dhul Hijjah"]


# ----------------------------------------------------------------- account
def google():
    """The Google account from Settings > Online Accounts: (address, needs a new sign-in, function that gives a token), or None."""
    import gi
    gi.require_version("Goa", "1.0")
    from gi.repository import Goa
    for o in Goa.Client.new_sync(None).get_accounts():
        a = o.get_account()
        if a.props.provider_type == "google":
            return a.props.presentation_identity, a.props.attention_needed, lambda o=o: next(x for x in o.get_oauth2_based().call_get_access_token_sync(None) if isinstance(x, str))   # comes with its lifetime
    return None


# ---------------------------------------------------------------- calendar
LINK = re.compile(r"https://(?:meet\.google\.com/[a-z-]+|[\w.-]*zoom\.us/[^\s<>\"]+|teams\.(?:microsoft|live)\.com/[^\s<>\"]+)")


def events(month):
    import gi
    gi.require_version("EDataServer", "1.2"); gi.require_version("ECal", "2.0"); gi.require_version("ICalGLib", "3.0")
    from gi.repository import ECal, EDataServer, ICalGLib as I
    y, m = map(int, month.split("-"))
    first = dt.datetime(y, m, 1) - dt.timedelta(days=7)
    last = dt.datetime(y, m, calendar.monthrange(y, m)[1]) + dt.timedelta(days=15)
    who = google()
    me = who[0].lower() if who else ""
    found, trouble = [], []

    def add(comp, start, end, name):
        if comp.get_status() == I.PropertyStatus.CANCELLED:
            return
        text, link = {}, ""
        p = comp.get_first_property(I.PropertyKind.ANY_PROPERTY)
        while p:
            n = p.get_property_name() or ""
            if n == "ATTENDEE" and me and (p.get_attendee() or "").lower().removeprefix("mailto:") == me and p.get_parameter_as_string("PARTSTAT") == "DECLINED":
                return
            if n == "X-GOOGLE-CONFERENCE":
                link = p.get_value_as_string() or ""
            text[n] = p.get_value_as_string() or ""
            p = comp.get_next_property(I.PropertyKind.ANY_PROPERTY)
        if not link.startswith("https://"):
            hit = LINK.search(text.get("LOCATION", "") + " " + text.get("DESCRIPTION", "").replace("\\n", " ").replace("\\,", ","))
            link = hit[0] if hit else ""
        where = (comp.get_location() or "").strip()
        a, b = start.as_timet_with_zone(start.get_timezone()), end.as_timet_with_zone(end.get_timezone())
        whole = start.is_date()
        if whole:               # a date has no time zone: count it from local midnight
            a = time.mktime((start.get_year(), start.get_month(), start.get_day(), 0, 0, 0, 0, 0, -1))
            b = time.mktime((end.get_year(), end.get_month(), end.get_day(), 0, 0, 0, 0, 0, -1))
        found.append({"title": (comp.get_summary() or "Busy").strip(), "start": int(a) * 1000, "end": int(max(a, b)) * 1000, "allDay": whole,
                      "where": "" if where.startswith("http") else where, "link": link, "calendar": name})

    registry = EDataServer.SourceRegistry.new_sync(None)
    for s in registry.list_enabled(EDataServer.SOURCE_EXTENSION_CALENDAR):
        if not s.get_extension(EDataServer.SOURCE_EXTENSION_CALENDAR).get_selected() or s.get_uid() == "birthdays":
            continue
        try:
            c = ECal.Client.connect_sync(s, ECal.ClientSourceType.EVENTS, 0xFFFFFFFF, None)     # do not wait for the network
            c.set_default_timezone(ECal.util_get_system_timezone() or I.Timezone.get_utc_timezone())
            if c.check_refresh_supported() and "--fresh" in sys.argv:
                c.refresh_sync(None)
            c.generate_instances_sync(int(first.timestamp()), int(last.timestamp()), None, lambda comp, a, b, *_: add(comp, a, b, s.get_display_name()) or True)
        except Exception as e:
            trouble.append(f"{s.get_display_name()}: {e}")
    seen = {}
    for e in found:             # the same meeting can sit in two calendars
        seen.setdefault((e["title"], e["start"], e["end"]), e)
    out("events", month=month, events=sorted(seen.values(), key=lambda e: (e["start"], not e["allDay"])), trouble=trouble)


# -------------------------------------------------------------------- mail
def words(raw):
    try:
        return " ".join(str(email.header.make_header(email.header.decode_header(raw or ""))).split())
    except (LookupError, ValueError):
        return " ".join((raw or "").split())


def connect():
    """An open, read-only inbox and its address; or None after saying why not."""
    who = google()
    if not who:
        return out("mail", state="none", address="", unread=0, mails=[])
    address, again, token = who
    if again:
        return out("mail", state="again", address=address, unread=0, mails=[])
    try:
        box = imaplib.IMAP4_SSL("imap.gmail.com", timeout=15)
        box.authenticate("XOAUTH2", lambda _: f"user={address}\1auth=Bearer {token()}\1\1".encode())
        box.select("INBOX", readonly=True)          # read-only: looking never marks a mail as read
        return box, address
    except imaplib.IMAP4.abort as e:                # the connection broke
        out("mail", state="offline", address=address, unread=0, mails=[], why=str(e)[:200])
    except imaplib.IMAP4.error as e:
        out("mail", state="refused", address=address, unread=0, mails=[], why=str(e)[:200])
    except Exception as e:
        out("mail", state="offline", address=address, unread=0, mails=[], why=str(e)[:200])


def report(box, address):
    ids = box.uid("SEARCH", "UNSEEN")[1][0].split()
    following = box.response("UIDNEXT")[1][0]       # said once, when the inbox is opened
    mails = []
    if ids:
        for part in box.uid("FETCH", b",".join(ids[-MAILS:]).decode(), "(UID X-GM-THRID INTERNALDATE BODY.PEEK[HEADER.FIELDS (FROM SUBJECT)])")[1]:
            if not isinstance(part, tuple):
                continue
            head = email.message_from_bytes(part[1])
            name, addr = email.utils.parseaddr(words(head["From"]))
            when = imaplib.Internaldate2tuple(part[0])
            thread = re.search(rb"X-GM-THRID (\d+)", part[0])
            url = "https://mail.google.com/mail/?" + urllib.parse.urlencode({"authuser": address}) + "#inbox"
            mails.append({"uid": int(re.search(rb"\bUID (\d+)", part[0])[1]), "from": name or addr, "subject": words(head["Subject"]) or "(no subject)",
                          "time": int(time.mktime(when)) * 1000 if when else 0, "url": url + (f"/{int(thread[1]):x}" if thread else "")})
    top = max([int(i) for i in ids] + [int(following) - 1 if following else 0])
    out("mail", state="ok", address=address, unread=len(ids), top=top, mails=sorted(mails, key=lambda m: -m["time"]))
    return mails


def mail():
    got = connect()
    if got:
        report(*got)
        got[0].logout()


def note(mails, last):
    """Writes down how long each new mail took from Gmail to here. Times only, nothing about the mail."""
    newest = max([m["uid"] for m in mails], default=0)
    if last:
        CACHE.mkdir(parents=True, exist_ok=True)
        with TIMES.open("a") as f:
            for m in mails:
                if m["uid"] > last:
                    f.write(f"{dt.datetime.now():%F %T}  {time.time() - m['time'] / 1000:.0f} s\n")
    return max(last, newest) or 1


def watch():
    """Stays connected; Gmail says so when the inbox changes."""
    last = tries = 0
    ctypes.CDLL(None).prctl(1, signal.SIGTERM)      # ends together with the bar that started it
    while True:
        got = connect()
        if got:
            box = got[0]
            tries = 0
            try:
                while True:
                    box.response("EXISTS")          # what is said from here on is news
                    last = note(report(*got), last)
                    # Asking every WAIT seconds finds a dead line, and mail that Gmail did not announce.
                    while not box.response("EXISTS")[1][0]:
                        with box.idle(duration=WAIT) as news:
                            if any(kind in CHANGE for kind, _ in news):
                                break
                        box.noop()
                    time.sleep(0.4)                 # several mails often come together
            except (imaplib.IMAP4.error, OSError):
                pass
            try:
                box.shutdown()
            except OSError:
                pass
            time.sleep(PAUSE)
        else:
            tries = min(tries + 1, 5)
            time.sleep(min(60, PAUSE * 2 ** tries))


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else ""
    try:
        if what == "weather": weather()
        elif what == "events": events(sys.argv[2])
        elif what == "mail": mail()
        elif what == "watch": watch()
        elif what == "prayers": prayers(sys.argv[2])
        elif what == "place": set_place(" ".join(sys.argv[2:]))
        else: sys.exit(__doc__)
    except Exception as e:
        out("error", of=what, why=f"{type(e).__name__}: {e}"[:300])
