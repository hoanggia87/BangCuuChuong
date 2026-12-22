"""Quay một cảnh demo trên simulator (iPhone 17 Pro Max) kèm nhật ký âm thanh của app.
Chạy: python3 video/record.py <tên> <số giây> -- <cờ khởi động app…>
Kết quả: video/build/<tên>.mp4 (30 khung/giây, tính từ 0) và video/build/<tên>.json (mốc mở app + sự kiện)."""
import json, os, signal, subprocess, sys, time

here = os.path.dirname(os.path.abspath(__file__))
build = os.path.join(here, 'build'); os.makedirs(build, exist_ok=True)
name, seconds = sys.argv[1], float(sys.argv[2])
app_args = sys.argv[sys.argv.index('--') + 1:]
BID = 'vn.hoanggia.bangcuuchuong'
APP = os.path.join(here, '..', '.dd/Build/Products/Debug-iphonesimulator/BangCuuChuong.app')
sh = lambda *a: subprocess.run(a, capture_output=True, text=True)

sim = [l for l in sh('xcrun', 'simctl', 'list', 'devices', 'available').stdout.splitlines() if 'iPhone 17 Pro Max (' in l][0]
SIM = sim.split('(')[1].split(')')[0]
if '(Booted)' not in sim:
    sh('xcrun', 'simctl', 'boot', SIM)
subprocess.run(['xcrun', 'simctl', 'bootstatus', SIM, '-b'], capture_output=True, timeout=180)
sh('xcrun', 'simctl', 'status_bar', SIM, 'override', '--time', '9:41', '--batteryState', 'charged',
   '--batteryLevel', '100', '--wifiBars', '3', '--cellularBars', '4')
sh('xcrun', 'simctl', 'terminate', SIM, BID); sh('xcrun', 'simctl', 'uninstall', SIM, BID)
sh('xcrun', 'simctl', 'install', SIM, APP)

raw = os.path.join(build, f'{name}.mov')
if os.path.exists(raw): os.remove(raw)
rec = subprocess.Popen(['xcrun', 'simctl', 'io', SIM, 'recordVideo', '--codec=h264', '--force', raw],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
t0 = time.time(); time.sleep(1.5)
sh('xcrun', 'simctl', 'launch', SIM, BID, '-demoLog', *app_args)
time.sleep(seconds)
wall = time.time() - t0
rec.send_signal(signal.SIGINT); rec.wait(); time.sleep(0.5)
container = sh('xcrun', 'simctl', 'get_app_container', SIM, BID, 'data').stdout.strip()
events_path = os.path.join(container, 'Documents', 'demo-events.json')
events = json.load(open(events_path)) if os.path.exists(events_path) else []
sh('xcrun', 'simctl', 'status_bar', SIM, 'clear')

mp4 = os.path.join(build, f'{name}.mp4')
subprocess.run(['ffmpeg', '-y', '-hide_banner', '-loglevel', 'error', '-i', raw, '-vf', f'setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop_duration={wall:.1f},fps=30,trim=duration={wall:.2f}',
                '-an', '-c:v', 'libx264', '-crf', '16', '-preset', 'fast', mp4], check=True)
# Mốc mở app = lần đổi cảnh lớn đầu tiên (màn hình chính iOS → màn khởi động của app)
probe = subprocess.run(['ffmpeg', '-hide_banner', '-i', mp4, '-vf', "scale=330:-1,select='gt(scene,0.1)',showinfo",
                        '-f', 'null', '-'], capture_output=True, text=True).stderr
times = [float(x.split(':')[1]) for x in probe.split() if x.startswith('pts_time:')]
times = [t for t in times if t > 0.3]
launch = times[0] if times else 0.0
json.dump({'video': f'build/{name}.mp4', 'launch': launch, 'events': events}, open(os.path.join(build, f'{name}.json'), 'w'),
          ensure_ascii=False, indent=1)
dur = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', mp4],
                     capture_output=True, text=True).stdout.strip()
print(f'{name}: {float(dur):.1f}s, mở app ở {launch:.2f}s, {len(events)} sự kiện')
for e in events[:40]:
    print(f"   {launch + e['t']:6.2f}  {e['e']}")
