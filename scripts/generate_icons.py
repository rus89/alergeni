#!/usr/bin/env python3
# ABOUTME: Renders Udahni's vector identity into launcher and store assets.
# ABOUTME: Keeps adaptive marks sized for Android's 72-unit visible viewport.

from copy import deepcopy
from pathlib import Path
import shutil
import subprocess
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
SVG = '{http://www.w3.org/2000/svg}'
ET.register_namespace('', SVG[1:-1])
source = ET.parse(ROOT / 'assets/icon/icon.svg').getroot()


def render(svg, destination, size=1024):
    destination.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ['rsvg-convert', '--width', str(size), '--height', str(size),
         '--output', str(destination)],
        input=ET.tostring(svg), check=True,
    )


render(source, ROOT / 'assets/icon/icon.png')
render(source, ROOT / 'fastlane/metadata/android/sr/images/icon.png', 512)
mark = source.find(f'{SVG}g[@id="mark"]')
for name, monochrome in [('foreground', False), ('monochrome', True)]:
    layer = ET.Element(f'{SVG}svg', {'viewBox': '0 0 108 108'})
    viewport = ET.SubElement(layer, f'{SVG}g', {'transform': 'translate(18 18) scale(.72)'})
    artwork = deepcopy(mark)
    if monochrome:
        for element in artwork.iter():
            if 'fill' in element.attrib:
                element.set('fill', '#FFFFFF')
    viewport.append(artwork)
    render(layer, ROOT / f'assets/icon/{name}.png')

# The icon set keeps its existing name and needs no Xcode build-setting changes.
project = ROOT / 'ios/Runner.xcodeproj/project.pbxproj'
settings = project.read_bytes()
try:
    subprocess.run(['dart', 'run', 'flutter_launcher_icons'], cwd=ROOT, check=True)
finally:
    project.write_bytes(settings)
for icon in (ROOT / 'android/app/src/main/res').glob('mipmap-*/launcher_icon.png'):
    shutil.copyfile(icon, icon.with_name('ic_launcher.png'))
