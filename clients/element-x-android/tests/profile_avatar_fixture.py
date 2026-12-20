"""Serve and identify synthetic room-only avatars in the native clients."""
import hashlib
import io
import json
import time
from urllib.parse import quote, urlsplit
from urllib.request import Request

from PIL import Image, ImageDraw

MATRIX_ORIGIN = 'http://127.0.0.1:18769'
ROOM_AVATAR_COLORS = ((233, 40, 138), (31, 202, 162))
SECOND_ROOM_AVATAR_COLORS = ((216, 82, 36), (81, 53, 214))


def publish_room_avatar(opener, token, evidence, colors=ROOM_AVATAR_COLORS, filename='room-profile-fixture.png'):
    image = Image.new('RGB', (96, 96), colors[0])
    ImageDraw.Draw(image).rectangle((48, 0, 95, 95), fill=colors[1])
    buffer = io.BytesIO()
    image.save(buffer, format='PNG')
    payload = buffer.getvalue()
    headers = {'Authorization': 'Bearer ' + token}
    upload = Request(MATRIX_ORIGIN + '/_matrix/media/v3/upload?filename=' + quote(filename, safe=''), payload,
                     {**headers, 'Content-Type': 'image/png'})
    with opener.open(upload, timeout=15) as response:
        avatar = json.load(response)['content_uri']
    uri = urlsplit(avatar)
    assert uri.scheme == 'mxc' and uri.netloc == '127.0.0.1:18769' and uri.path.count('/') == 1, avatar
    content = quote(uri.netloc, safe=':') + '/' + quote(uri.path[1:], safe='')
    readback = Request(MATRIX_ORIGIN + '/_matrix/media/v3/download/' + content, headers=headers)
    with opener.open(readback, timeout=15) as response:
        assert response.read() == payload, 'Uploaded avatar did not match the independent media readback'
    (evidence / filename).write_bytes(payload)
    return {'mxc': avatar, 'fixtureSha256': hashlib.sha256(payload).hexdigest()}


def avatar_color_counts(screenshot, bounds, expected_colors):
    with Image.open(screenshot) as image:
        crop = image.convert('RGB').crop(bounds)
    width, height = crop.size
    assert width > 0 and height > 0, bounds
    colors = crop.getcolors(width * height)
    return [sum(count for count, actual in colors if all(abs(a - b) <= 8 for a, b in zip(actual, expected)))
            for expected in expected_colors]


def verify_avatar_pixels(screenshot, bounds, colors=ROOM_AVATAR_COLORS):
    counts = avatar_color_counts(screenshot, bounds, colors)
    area = (bounds[2] - bounds[0]) * (bounds[3] - bounds[1])
    assert min(counts) >= max(15, area // 20), f'Room avatar colors missing from the visible profile image: {counts}'
    return counts


def capture_room_avatar(evidence, capture, name, bounds, colors=ROOM_AVATAR_COLORS):
    deadline = time.monotonic() + 15
    while True:
        capture(name)
        try:
            pixels = verify_avatar_pixels(evidence / (name + '.png'), bounds, colors)
        except AssertionError:
            if time.monotonic() >= deadline:
                raise
            time.sleep(0.5)
        else:
            return {'bounds': list(bounds), 'fixtureColorPixels': pixels, 'screenshot': name + '.png'}
