"""Run `python tests/pages_paths.py` after `python build.py` to check Pages routing."""

import sys
import unittest
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urljoin


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from build import pack, render_scene
from src.picker import SCENES


class ScenePage(HTMLParser):
    def __init__(self, html):
        super().__init__()
        self.base_href = ''
        self.heading = ''
        self.links = []
        self.link = None
        self.text_tag = None
        self.feed(html)
        self.close()

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if tag == 'base' and not self.base_href:
            self.base_href = attrs.get('href', '')
        elif tag == 'a' and 'scene-link' in attrs.get('class', '').split():
            self.link = {'href': attrs['href'], 'current': attrs.get('aria-current'), 'title': '', 'previews': []}
            self.links.append(self.link)
        elif tag == 'img' and self.link is not None:
            self.link['previews'].append(attrs['data-preview'])
        elif tag in ('h1', 'strong'):
            self.text_tag = tag

    def handle_endtag(self, tag):
        if self.text_tag == tag:
            self.text_tag = None
        if tag == 'a':
            self.link = None

    def handle_data(self, text):
        if self.text_tag == 'h1':
            self.heading += text
        elif self.text_tag == 'strong' and self.link is not None:
            self.link['title'] += text


def directory(slug):
    return '' if slug == 'kansas' else f'{slug}/'


class PagesPaths(unittest.TestCase):
    def test_published_scenes_and_picker(self):
        docs = ROOT / 'docs'
        scene_titles = {metadata[1]: slug for slug, metadata in SCENES.items()}
        for slug, metadata in SCENES.items():
            with self.subTest(page=slug):
                page_file = docs / directory(slug) / 'index.html'
                html = page_file.read_text(encoding='utf-8')
                self.assertEqual(html, pack(render_scene(slug)), f'Rebuild {page_file.relative_to(ROOT)}')
                page = ScenePage(html)
                self.assertEqual(page.heading.strip(), metadata[1])
                self.assertCountEqual([link['title'] for link in page.links], scene_titles.keys())
                current = [link['title'] for link in page.links if link['current'] == 'page']
                self.assertEqual(current, [metadata[1]])

                for mount in ('https://owner.github.io/', 'https://owner.github.io/prairie-demo/'):
                    for suffix in ('', 'index.html'):
                        page_url = mount + directory(slug) + suffix
                        base = urljoin(page_url, page.base_href)
                        for link in page.links:
                            target = scene_titles[link['title']]
                            with self.subTest(url=page_url, target=target):
                                self.assertEqual(urljoin(base, link['href']), mount + directory(target))
                                preview_urls = [urljoin(base, path) for path in link['previews']]
                                self.assertEqual(preview_urls, [mount + f'previews/{target}.webp'])

        for slug in SCENES:
            with self.subTest(thumbnail=slug):
                image = (docs / 'previews' / f'{slug}.webp').read_bytes()
                self.assertEqual(image[:4], b'RIFF')
                self.assertEqual(image[8:12], b'WEBP')
                self.assertEqual(int.from_bytes(image[4:8], 'little'), len(image) - 8)


if __name__ == '__main__':
    unittest.main()
