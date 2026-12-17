"""Run Terraform while keeping private diagnostics out of job logs."""

import json
import os
from pathlib import Path
import subprocess
import sys

from .errors import Rejected
from .policy import inspect_plan, parse

ROOT = Path(__file__).resolve().parents[1]


def log(level, message):
    print(f'{level}: {message}', file=sys.stderr if level in ('WARN', 'ERROR') else sys.stdout, flush=True)


def terraform_env():
    environment = {key: os.environ[key] for key in ('PATH', 'HOME', 'LANG', 'TMPDIR') if key in os.environ}
    for key in ('CLOUDFLARE_API_TOKEN', 'AWS_ACCESS_KEY_ID', 'AWS_SECRET_ACCESS_KEY'):
        if not os.environ.get(key):
            raise Rejected('An infrastructure credential is missing.')
        environment[key] = os.environ[key]
    environment.update({'TF_IN_AUTOMATION': 'true', 'AWS_EC2_METADATA_DISABLED': 'true'})
    return environment


def command(root, args, directory, label, allowed=(0,), capture=False):
    logs = directory / 'logs'
    logs.mkdir(mode=0o700, exist_ok=True)
    environment = terraform_env()
    environment['TF_DATA_DIR'] = str(directory / 'tfdata' / label.split('.')[0])
    cache = directory / 'provider-cache'
    cache.mkdir(mode=0o700, exist_ok=True)
    environment['TF_PLUGIN_CACHE_DIR'] = str(cache)
    result = subprocess.run(['terraform', '-chdir=' + str(root), *args],
                            env=environment, capture_output=True)
    if not capture:
        (logs / (label + '.stdout.log')).write_bytes(result.stdout)
    (logs / (label + '.stderr.log')).write_bytes(result.stderr)
    if result.returncode not in allowed:
        stage = label.rsplit('.', 1)[-1]
        details = (result.stdout + result.stderr).decode(errors='replace').lower()
        reasons = (
            ('cannot use the access token from location', 'Cloudflare rejected the runner IP.'),
            ('cloudflare is not authorized', 'Cloudflare rejected the Terraform token permissions.'),
            ('authentication error', 'A provider rejected authentication.'),
            ('invalid access key id', 'The remote state endpoint rejected the access key.'),
            ('invalidaccesskeyid', 'The remote state endpoint rejected the access key.'),
            ('accessdenied', 'The provider denied access to a required resource.'),
            ('error acquiring the state lock', 'Terraform could not acquire the state lock.'),
            ('a zone entrypoint ruleset already exists', 'An existing Cloudflare phase requires its ruleset ID.'),
            ('failed to query available provider packages', 'Terraform could not download the pinned provider.'),
            ('provider produced inconsistent result', 'The provider returned a result inconsistent with the plan.'),
            ('unsupported argument', 'Terraform rejected a configuration argument.'),
            ('invalid function argument', 'Terraform rejected a configuration value.'),
            ('failed to execute http request', 'The provider could not complete an HTTP request.'),
        )
        reason = next((message for marker, message in reasons if marker in details), '')
        raise Rejected(f'Terraform {stage} failed. {reason} Private diagnostics contain the details.')
    return result


def plan_target(source, root, directory):
    name = root['name']
    working = source / root['directory']
    saved_plan = directory / (name + '.tfplan')
    command(working, ['init', '-reconfigure', '-input=false', '-no-color', '-lockfile=readonly',
                      '-backend-config=' + str(directory / 'backend.hcl'), '-backend-config=key=' + root['state_key']], directory, name + '.init')
    command(working, ['validate', '-no-color'], directory, name + '.validate')
    result = command(working, ['plan', '-input=false', '-no-color', '-lock-timeout=5m', '-detailed-exitcode',
                              '-out=' + str(saved_plan)], directory, name + '.plan', allowed=(0, 2))
    if result.returncode == 2:
        plan = command(working, ['show', '-json', str(saved_plan)], directory, name + '.show', capture=True)
        inspect_plan(json.loads(plan.stdout))
        return working, saved_plan, name
    return None


