import os

print("CrateOS Smart Shuffle Engine Online. (VERBOSE MODE)")

# Using internal Docker network name instead of the 192.168 IP
NAVIDROME_URL = "http://navidrome:4533/rest"
USER = "ServerMan"
PASS = os.environ.get("NAVIDROME_PASSWORD", "")
LB_USER = "YOUR_LISTENBRAINZ_USERNAME"  # <-- CHANGE THIS
LB_TOKEN = os.environ.get("LB_TOKEN", "")
if not LB_TOKEN:
    raise SystemExit("LB_TOKEN env var not set")
MUSIC_ROOT = "/music"

def get_now_playing():
    try:
        r = requests.get(f"{NAVIDROME_URL}/getNowPlaying", params={"u": USER, "p": PASS, "v": "1.16.1", "c": "CrateOS", "f": "json"})
        data = r.json()
        
        # DEBUG: Print exactly what Navidrome is saying
        status = data.get("subsonic-response", {}).get("status")
        if status == "failed":
            print(f"❌ Navidrome Auth Failed: {data}")
            return None
            
        now_playing = data.get("subsonic-response", {}).get("nowPlaying", {})
        if "entry" in now_playing:
            return now_playing["entry"][0]
        else:
            print("⏳ Navidrome says nothing is actively playing right now...")
            
    except Exception as e:
        print(f"❌ Network Error connecting to Navidrome: {e}")
    return None

def get_recommendation():
    try:
        print("🧠 Asking ListenBrainz for a recommendation...")
        headers = {"Authorization": f"Token {LB_TOKEN}"}
        r = requests.get(f"https://api.listenbrainz.org/1/cf/recommendation/user/{LB_USER}/recording", headers=headers, params={"count": 1})
        if r.status_code == 200:
            rec = r.json()["payload"]["recordings"][0]
            return rec["artist_name"], rec["recording_name"]
        else:
            print(f"❌ LB Error: {r.status_code} - {r.text}")
    except Exception as e:
        print(f"❌ Error getting LB recommendation: {e}")
    return None, None

def download_and_inject(artist, title):
    print(f"🎯 Injecting Recommendation: {artist} - {title}")
    out_path = f"{MUSIC_ROOT}/Smart_Shuffle/{artist} - {title}.mp3"
    
    if os.path.exists(out_path):
        print("⏭️ Track already downloaded. Skipping.")
        return

    cmd = [
        "yt-dlp", "-x", "--audio-format", "mp3", "--audio-quality", "0",
        "--embed-thumbnail", "--add-metadata",
        "-o", out_path,
        f"ytsearch1:{artist} {title} official audio"
    ]
    print(f"⬇️ Downloading via yt-dlp...")
    subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    
    print("🔄 Forcing Navidrome Scan...")
    requests.get(f"{NAVIDROME_URL}/startScan", params={"u": USER, "p": PASS, "v": "1.16.1", "c": "CrateOS", "f": "json"})
    print("✅ Download complete and scanned into Navidrome!")

last_played = None

while True:
    track = get_now_playing()
    if track and track.get("id") != last_played:
        print(f"\n🎵 --------------------------------")
        print(f"🎵 NOW PLAYING: {track.get('artist')} - {track.get('title')}")
        print(f"🎵 --------------------------------")
        last_played = track.get("id")
        
        rec_artist, rec_title = get_recommendation()
        if rec_artist and rec_title:
            download_and_inject(rec_artist, rec_title)
            
    time.sleep(10)
