import tempfile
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

    def test_provisioners_are_rejected(self):
        with self.assertRaises(Rejected):
            reject_executors({'provisioner': {'local-exec': {}}})


if __name__ == '__main__':
    unittest.main()
