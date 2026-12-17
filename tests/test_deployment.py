import tempfile
import hashlib
from types import SimpleNamespace
import unittest
from pathlib import Path
from unittest.mock import patch

from deployment.errors import Rejected
from deployment.policy import inspect_plan, reject_executors, validate_source


class DeploymentPolicyTests(unittest.TestCase):
    def test_destroy_and_replace_are_blocked(self):
        for actions in (['delete'], ['create', 'delete'], ['delete', 'create']):
            with self.subTest(actions=actions), self.assertRaises(Rejected):
                inspect_plan({'resource_changes': [{'change': {'actions': actions}}]})

    def test_unpinned_module_commit_is_rejected_before_fetch(self):
        with tempfile.TemporaryDirectory() as directory, patch('deployment.policy.subprocess.run') as run:
            with self.assertRaises(Rejected):
                validate_source(Path(directory), {'module_sha': 'main', 'roots': []}, '')
            run.assert_not_called()

    def test_pinned_remote_module_with_numeric_name_is_validated(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            root = base / 'private'
            root.mkdir()
            module = base / 'clone' / 'source' / 'modules' / 'f2b'
            module.mkdir(parents=True)
            (module / 'main.tf').write_text('resource "cloudflare_d1_database" "managed" {}\n')
            sha = 'a' * 40
            (root / 'main.tf').write_text('module "f2b" {\n source = "git::https://github.com/haturatu/cftf.git//modules/f2b?ref=' + sha + '"\n}\n')
            (root / '.terraform.lock.hcl').write_text('trusted lock')
            lock = hashlib.sha256(b'trusted lock').hexdigest()
            config = {'module_sha': sha, 'provider_version': '5.28.1', 'roots': [{'directory': '.'}]}
            fake_temp = SimpleNamespace(name=str(base / 'clone'), cleanup=lambda: None)
            with patch('deployment.policy.tempfile.TemporaryDirectory', return_value=fake_temp), \
                 patch('deployment.policy.subprocess.run', return_value=SimpleNamespace(stdout=sha)):
                validate_source(root, config, lock)

    def test_provisioners_are_rejected(self):
        with self.assertRaises(Rejected):
            reject_executors({'provisioner': {'local-exec': {}}})


if __name__ == '__main__':
    unittest.main()
