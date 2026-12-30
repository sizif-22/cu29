#!/usr/bin/env python3
"""Slack from the dock's menu: active or away, and pausing notifications for real, so colleagues see it too.

slack.py state | away | active | pause MINUTES | resume      prints one JSON object
slack.py connect                                              asks for the key, once, in a terminal

The key belongs to a small Slack app that you create in your own workspace. It is kept in the login keyring.
"""
import getpass, json, os, subprocess, sys, urllib.error, urllib.parse, urllib.request

API = os.environ.get("CU29_SLACK_API", "https://slack.com/api/")
KEY = ["service", "cu29-slack"]
MANIFEST = {
    "display_information": {"name": "My desktop", "description": "Sets me active or away and pauses my notifications from my own desktop."},
    "oauth_config": {"scopes": {"user": ["users:read", "users:write", "dnd:read", "dnd:write"]}},
    "settings": {"org_deploy_enabled": False, "socket_mode_enabled": False, "token_rotation_enabled": False},
}


def key():
    return subprocess.run(["secret-tool", "lookup", *KEY], capture_output=True, text=True).stdout.strip()


def call(method, token, **data):
    ask = urllib.request.Request(API + method, urllib.parse.urlencode(data).encode(), {"Authorization": "Bearer " + token})
    with urllib.request.urlopen(ask, timeout=10) as answer:
        return json.load(answer)


def state(token):
    if not token:
        return {"linked": False}
    me = call("users.getPresence", token)
    if not me.get("ok"):
        return {"linked": False, "why": me.get("error", "")}
    rest = call("dnd.info", token)
    return {"linked": True, "away": me.get("presence") == "away", "manual": bool(me.get("manual_away")),
            "until": rest.get("snooze_endtime", 0) * 1000 if rest.get("snooze_enabled") else 0}


def connect():
    link = "https://api.slack.com/apps?new_app=1&manifest_json=" + urllib.parse.quote(json.dumps(MANIFEST))
    print("Connect Slack to your desktop\n")
    print("1. A Slack page opens in your browser. Choose your workspace, then Next, then Create.")
    print("2. On the left: OAuth & Permissions. Press Install to <workspace>, then Allow.")
    print("   If it says Request to Install, an admin has to approve it first.")
    print("3. Copy the User OAuth Token. It starts with xoxp-\n")
    input("Press Enter to open the page. ")
    subprocess.run(["xdg-open", link], stderr=subprocess.DEVNULL)
    token = getpass.getpass("\nPaste the token here (it stays hidden), then Enter: ").strip()
    if not token.startswith("xoxp-"):
        return "That is not a User OAuth Token. Nothing was saved."
    got = state(token)
    if not got["linked"]:
        return "Slack refused it (" + got.get("why", "") + "). Nothing was saved."
    done = subprocess.run(["secret-tool", "store", "--label=Slack for the desktop menu", *KEY], input=token, text=True)
    return "Connected. Right-click Slack in the dock." if done.returncode == 0 else "The keyring did not take it."


if __name__ == "__main__":
    what = sys.argv[1]
    if what == "connect":
        try:
            print("\n" + connect())
        except (KeyboardInterrupt, EOFError):
            print("\nStopped. Nothing was saved.")
        except (urllib.error.URLError, OSError) as e:
            print("\nNo connection to Slack:", e)
        input("Press Enter to close. ")
        sys.exit()
    token = key()
    try:
        done = {"ok": True}
        if token:
            if what in ("away", "active"):
                done = call("users.setPresence", token, presence="away" if what == "away" else "auto")
            elif what == "pause":
                done = call("dnd.setSnooze", token, num_minutes=int(sys.argv[2]))
            elif what == "resume":
                done = call("dnd.endSnooze", token)
                if done.get("error") == "snooze_not_active":
                    done = {"ok": True}
        print(json.dumps({**state(token), "failed": "" if done.get("ok") else done.get("error", "unknown")}))
    except (urllib.error.URLError, OSError, ValueError) as e:
        print(json.dumps({"linked": bool(token), "failed": "offline"}))
