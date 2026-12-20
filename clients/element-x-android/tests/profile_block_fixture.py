"""Real Matrix messages used to compare native room timelines around a block."""
from contextlib import contextmanager
import secrets
import time
from urllib.error import HTTPError, URLError
from urllib.parse import quote


def send_verified_message(request, room_path, label, sender):
    nonce = secrets.token_hex(8)
    body = f'{label} {nonce}'
    result = request(room_path + '/send/m.room.message/' + nonce, {'msgtype': 'm.text', 'body': body}, 'PUT')
    event_id = result['event_id']
    path = room_path + '/event/' + quote(event_id, safe='')
    for attempt in range(1, 13):
        try:
            event = request(path)
            break
        except HTTPError as error:
            if error.code != 404 or attempt == 12:
                raise
            # Dendrite can acknowledge the send before event readback catches up.
            time.sleep(0.5)
    assert event['sender'] == sender and event['content']['body'] == body, 'Fixture message failed independent readback'
    return {'body': body, 'eventId': event_id, 'sender': sender, 'readbackAttempts': attempt}


@contextmanager
def private_direct_invite(request, invitee, label, invitee_request=None):
    name = f'{label} {secrets.token_hex(5)}'
    result = request('/createRoom', {
        'name': name,
        'preset': 'trusted_private_chat',
        'is_direct': True,
        'invite': [invitee],
        'initial_state': [{
            'type': 'm.room.encryption',
            'state_key': '',
            'content': {'algorithm': 'm.megolm.v1.aes-sha2'},
        }],
    }, 'POST')
    room_id = result['room_id']
    path = '/rooms/' + quote(room_id, safe='')
    try:
        member = request(path + '/state/m.room.member/' + quote(invitee, safe=''))
        assert member['membership'] == 'invite' and member.get('is_direct') is True
        assert request(path + '/state/m.room.encryption/')['algorithm'] == 'm.megolm.v1.aes-sha2'
        yield {'roomId': room_id, 'name': name}
    finally:
        try:
            if invitee_request is None:
                request(path + '/kick', {'user_id': invitee, 'reason': 'clean up the isolated test invite'}, 'POST')
            else:
                leave(invitee_request, path)
                assert request(path + '/state/m.room.member/' + quote(invitee, safe=''))['membership'] == 'leave'
        finally:
            leave(request, path)


def leave(request, room_path):
    for attempt in range(3):
        try:
            request(room_path + '/leave', {}, 'POST')
            return
        except (URLError, ConnectionError, TimeoutError) as error:
            cause = error.reason if isinstance(error, URLError) else error
            if attempt == 2 or not isinstance(cause, (ConnectionError, TimeoutError)):
                raise
            time.sleep(0.5)
