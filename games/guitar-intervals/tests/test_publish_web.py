"""Exercise the Pages layout without Git, network access or a full Web export."""
import tempfile
import unittest
from pathlib import Path

from tools.publish_web import FILES, runtime_version, stage_release


class ReleaseTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.build = Path(temp.name) / "export"
        self.site = Path(temp.name) / "site"
        self.build.mkdir()
        for name in FILES:
            (self.build / name).write_bytes(b"v1")

    def publish(self, version, runtime):
        (self.build / "index.pck").write_text(version)
        self.assertTrue(stage_release(self.build, self.site, "<head>", version))
        html = (self.site / "index.html").read_text()
        self.assertIn(f'<base href="./builds/{version}/">', html)
        self.assertEqual(runtime_version(html, version), runtime)
        builds = self.site / "builds"
        self.assertEqual((builds / version / "index.pck").read_text(), version)
        self.assertEqual((builds / runtime / "index.wasm").read_bytes(),
                         (self.build / "index.wasm").read_bytes())
        self.assertFalse(stage_release(self.build, self.site, "<head>", version))

    def test_packs_and_runtime_upgrades(self):
        a, b, c, d, e = (digit * 16 for digit in "abcde")
        self.publish(a, a)
        self.publish(b, a)
        self.publish(c, a)
        (self.build / "index.wasm").write_bytes(b"v2")
        self.publish(d, d)
        builds = self.site / "builds"
        # A cached copy of the previous landing page still needs a and c.
        self.assertEqual({p.name for p in builds.iterdir()}, {a, c, d})
        self.publish(e, d)
        self.assertEqual({p.name for p in builds.iterdir()}, {d, e})

    def test_loader_and_worklets_must_match(self):
        self.publish("0" * 16, "0" * 16)
        for i, name in enumerate(("index.js", "index.audio.worklet.js",
                                  "index.audio.position.worklet.js"), 1):
            (self.build / name).write_bytes(b"v2")
            self.publish(str(i) * 16, str(i) * 16)
