"""Small non-user files for native media tests."""

from base64 import b64decode
from contextlib import contextmanager
from html.parser import HTMLParser
import json
import re
import secrets
from urllib.parse import urlsplit
from xmlrpc.client import Binary, Fault


@contextmanager
def image_block_fixture(rpc, blog_id, username, password):
    title = 'ltb-wp-image-block-' + secrets.token_hex(5)
    paragraph = 'A paragraph before inserting the private site image.'
    initial = '<!-- wp:paragraph -->\n<p>' + paragraph + '</p>\n<!-- /wp:paragraph -->'
    post_id = rpc.wp.newPost(blog_id, username, password, {
        'post_type': 'post', 'post_status': 'draft', 'post_title': title, 'post_content': initial,
    })
    media_id = None
    try:
        png = b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jwioAAAAASUVORK5CYII=')
        media = rpc.wp.uploadFile(blog_id, username, password, {
            'name': title + '.png', 'type': 'image/png', 'bits': Binary(png), 'overwrite': False,
        })
        media_id = str(media['id'])
        yield {'postId': str(post_id), 'mediaId': media_id, 'title': title, 'paragraph': paragraph,
               'url': media['url'], 'filename': title + '.png'}
    finally:
        try:
            assert rpc.wp.deletePost(blog_id, username, password, post_id)
            try:
                item = rpc.wp.getPost(blog_id, username, password, post_id)
            except Fault as error:
                assert error.faultCode == 404
            else:
                assert item['post_status'] == 'trash'
                assert rpc.wp.deletePost(blog_id, username, password, post_id)
                try:
                    rpc.wp.getPost(blog_id, username, password, post_id)
                    raise AssertionError('The image-block draft remains on the private site')
                except Fault as error:
                    assert error.faultCode == 404
        finally:
            if media_id:
                assert rpc.wp.deletePost(blog_id, username, password, media_id)
                try:
                    rpc.wp.getMediaItem(blog_id, username, password, media_id)
                    raise AssertionError('The image-block fixture remains on the private site')
                except Fault as error:
                    assert error.faultCode == 404


class ImageBlockMarkup(HTMLParser):
    def __init__(self):
        super().__init__()
        self.images = []

    def handle_starttag(self, tag, attrs):
        if tag == 'img':
            self.images.append(dict(attrs))


def verified_image_block(post, fixture):
    if post['post_status'] != 'draft' or fixture['paragraph'] not in post['post_content']:
        return None
    blocks = re.findall(r'<!-- wp:image\s+(\{[^\n]*?\})\s*-->(.*?)<!-- /wp:image -->',
                        post['post_content'], flags=re.DOTALL)
    for attrs, html in blocks:
        if str(json.loads(attrs).get('id')) != fixture['mediaId']:
            continue
        parser = ImageBlockMarkup()
        parser.feed(html)
        for image in parser.images:
            if (urlsplit(image.get('src', '')).path == urlsplit(fixture['url']).path and
                    'wp-image-' + fixture['mediaId'] in (image.get('class') or '').split() and
                    ('altText' not in fixture or image.get('alt') == fixture['altText'])):
                return {'attachmentId':fixture['mediaId'],'postId':fixture['postId'],'status':'draft',
                        'imagePath':urlsplit(image['src']).path,'originalParagraphRetained':True,
                        'alternativeText':image.get('alt', '')}
    return None


def upload_pdf() -> bytes:
    objects = (
        b"<< /Type /Catalog /Pages 2 0 R >>",
        b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 72 72] /Resources << >> >>",
    )
    pdf = bytearray(b"%PDF-1.4\n")
    offsets = []
    for index, value in enumerate(objects, 1):
        offsets.append(len(pdf))
        pdf.extend(f"{index} 0 obj\n".encode() + value + b"\nendobj\n")
    start = len(pdf)
    pdf.extend(b"xref\n0 4\n0000000000 65535 f \n")
    for offset in offsets:
        pdf.extend(f"{offset:010} 00000 n \n".encode())
    pdf.extend(f"trailer\n<< /Size 4 /Root 1 0 R >>\nstartxref\n{start}\n%%EOF\n".encode())
    return bytes(pdf)
