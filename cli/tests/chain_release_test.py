import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))

import chain_release


class ChainReleaseTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.source = self.root / "source"
        self.source.mkdir()
        self.git(self.source, "init", "--quiet", "--template=")
        (self.source / "VERSION").write_text("5.0.0\n")
        (self.source / "cli").mkdir()
        executable = self.source / "cli" / "eidolons"
        executable.write_text("#!/bin/sh\nprintf 'test release, %s, %s\\n' \"$EIDOLONS_NEXUS\" \"$EIDOLONS_HOME\"\n")
        executable.chmod(0o755)
        self.git(self.source, "add", ".")
        self.git(self.source, "-c", "user.email=test@example.test", "-c", "user.name=Test",
                 "commit", "--quiet", "-m", "fixture release")
        self.git(self.source, "tag", "v5.0.0")
        self.pin = dict(chain_release.RELEASE)
        self.pin.update(
            commit=self.git(self.source, "rev-parse", "HEAD").decode().strip(),
            tree=self.git(self.source, "rev-parse", "HEAD^{tree}").decode().strip(),
            archive_sha256=hashlib.sha256(
                self.git(self.source, "archive", "--prefix=eidolons-5.0.0/", "HEAD")
            ).hexdigest(),
        )
        self.nexus = self.root / "nexus"

    @staticmethod
    def git(cwd, *args):
        return subprocess.check_output(["git", *args], cwd=cwd, env=chain_release._clean_env())

    def test_local_source_cannot_replace_pin_or_shadow_worker_executable(self):
        # The caller's checkout contents and PATH cannot supply release bytes.
        (self.source / "cli" / "eidolons").write_text("#!/bin/sh\nprintf '5.0.0\\n'\n")
        chain_release._clone(self.nexus, self.pin, self.source)
        with self.assertRaisesRegex(chain_release.ReleaseError, "tag, commit or tree mismatch"):
            chain_release.assert_verified_release(self.nexus)
        with patch.object(chain_release, "RELEASE", self.pin):
            env = chain_release.pinned_worker_env(self.nexus, {
                "PATH": os.pathsep.join((str(self.source / "cli"), os.defpath)),
                "EIDOLONS_HOME": str(self.source.parent),
                "EIDOLONS_NEXUS": str(self.source),
                "GIT_DIR": str(self.source / ".git"),
                "BASH_ENV": str(self.source / "evil-init.sh"),
            })
        self.assertEqual(shutil.which("eidolons", path=env["PATH"]), str(self.nexus / "cli" / "eidolons"))
        self.assertEqual(env["EIDOLONS_NEXUS"], str(self.nexus))
        self.assertEqual(env["EIDOLONS_HOME"], str(self.nexus.parent))
        self.assertNotIn("GIT_DIR", env)
        self.assertNotIn("BASH_ENV", env)
        self.assertEqual(subprocess.check_output(["eidolons"], env=env, text=True).strip(),
                         f"test release, {self.nexus}, {self.nexus.parent}")

    def test_archive_and_working_tree_must_match_even_with_same_version(self):
        chain_release._clone(self.nexus, self.pin, self.source)
        with patch.object(chain_release, "RELEASE", self.pin):
            with patch.dict(self.pin, archive_sha256="0" * 64):
                with self.assertRaisesRegex(chain_release.ReleaseError, "archive digest mismatch"):
                    chain_release.assert_verified_release(self.nexus)
            self.git(self.nexus, "update-index", "--skip-worktree", "cli/eidolons")
            (self.nexus / "cli" / "eidolons").write_text("#!/bin/sh\nprintf '5.0.0\\n'\n")
            self.assertEqual(self.git(self.nexus, "status", "--porcelain"), b"")
            with self.assertRaisesRegex(chain_release.ReleaseError, "Checked-out files disagree.*cli/eidolons"):
                chain_release.pinned_worker_env(self.nexus)

    def test_exact_tag_reference_is_required_even_when_head_is_pinned(self):
        chain_release._clone(self.nexus, self.pin, self.source)
        self.git(self.nexus, "tag", "--delete", self.pin["tag"])
        self.assertEqual(self.git(self.nexus, "rev-parse", "HEAD").decode().strip(), self.pin["commit"])
        with patch.object(chain_release, "RELEASE", self.pin):
            with self.assertRaisesRegex(chain_release.ReleaseError, "Could not resolve the exact Git tag"):
                chain_release.assert_verified_release(self.nexus)

    def test_adapter_drift_breaks_installation_binding(self):
        adapter = self.root / ".codex" / "agents" / "ramza.toml"
        adapter.parent.mkdir(parents=True)
        adapter.write_text('name = "ramza"\n')
        metadata = {"installation_sha256": chain_release._install_digest(self.root)}
        chain_release.assert_verified_install(self.root, metadata)
        adapter.write_text('name = "ramza"\nmodel = "gpt-6-luna"\n')
        with self.assertRaisesRegex(chain_release.ReleaseError, "changed during qualification"):
            chain_release.assert_verified_install(self.root, metadata)


if __name__ == "__main__":
    unittest.main()
