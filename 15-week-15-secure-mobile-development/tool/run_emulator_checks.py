"""Run Android checks and capture original emulator pixels. No credentials in arguments."""
from pathlib import Path
import re
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
shots = root / 'screenshots'
shots.mkdir(exist_ok=True)
adb = ['adb', '-s', 'emulator-5554']
command = [
    'flutter', 'test', 'integration_test/ai_chat_test.dart',
    '-d', 'emulator-5554', '--reporter', 'expanded',
]
proc = subprocess.Popen(command, cwd=root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
for line in proc.stdout:
    print(line, end='', flush=True)
    match = re.search(r'SCREENSHOT:([a-zA-Z0-9_]+)', line)
    if match:
        if match[1] in {'04_api_settings', '06_image_sources'}:
            with (shots / (match[1] + '.png')).open('wb') as output:
                subprocess.run(adb + ['exec-out', 'screencap', '-p'], stdout=output, check=True)
sys.exit(proc.wait())
