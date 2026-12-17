"""Validate Terraform configuration before it receives infrastructure credentials."""

import hashlib
import re
import subprocess
import tempfile
from pathlib import Path
import hcl2
from hcl2.utils import SerializationOptions
from .errors import Rejected

OPTIONS = SerializationOptions(explicit_blocks=False, strip_string_quotes=True, with_comments=False)
RESOURCES = {
    'cloudflare_zone', 'cloudflare_zone_setting', 'cloudflare_dns_record', 'cloudflare_ruleset',
    'cloudflare_r2_bucket', 'cloudflare_r2_managed_domain', 'cloudflare_r2_bucket_lifecycle',
    'cloudflare_r2_bucket_cors', 'cloudflare_workers_script', 'cloudflare_workers_cron_trigger',
    'cloudflare_workers_route', 'cloudflare_workers_custom_domain', 'cloudflare_workers_script_subdomain',
    'cloudflare_d1_database', 'cloudflare_zero_trust_organization',
    'cloudflare_zero_trust_access_application', 'cloudflare_zero_trust_access_service_token',
    'cloudflare_bot_management', 'cloudflare_url_normalization_settings', 'cloudflare_zone_dnssec',
    'cloudflare_managed_transforms', 'cloudflare_leaked_credential_check',
    'cloudflare_authenticated_origin_pulls_settings', 'cloudflare_access_rule',
    'cloudflare_user_agent_blocking_rule', 'cloudflare_origin_cloud_region',
    'cloudflare_origin_ca_certificate', 'cloudflare_list', 'cloudflare_turnstile_widget',
    'cloudflare_zero_trust_access_identity_provider', 'cloudflare_r2_custom_domain',
}


def parse(path):
    try:
        return hcl2.loads(Path(path).read_text(), serialization_options=OPTIONS)
    except Exception:
        raise Rejected('Invalid HCL configuration.') from None


def reject_executors(value):
    if isinstance(value, dict):
        if ({'provisioner', 'connection', 'ephemeral'} & value.keys()
                or ('action' in value and not isinstance(value['action'], str))):
            raise Rejected('Terraform executors are not permitted.')
        for item in value.values():
            reject_executors(item)
    elif isinstance(value, list):
        for item in value:
            reject_executors(item)


def validate_source(source, config, lock_digest):
    source = Path(source).resolve()
    visited = set()
    sha = config.get('module_sha', '')
    if not re.fullmatch(r'[0-9a-f]{40}', sha):
        raise Rejected('Public module commit must be pinned to a full SHA.')
    temp = tempfile.TemporaryDirectory(prefix='cftf-modules-')
    module_source = Path(temp.name) / 'source'
    try:
        subprocess.run(['git', 'clone', '--quiet', '--no-checkout', 'https://github.com/haturatu/cftf.git', str(module_source)], check=True, capture_output=True)
        subprocess.run(['git', '-C', str(module_source), 'checkout', '--quiet', '--detach', sha], check=True, capture_output=True)
        actual = subprocess.run(['git', '-C', str(module_source), 'rev-parse', 'HEAD'], check=True, capture_output=True, text=True).stdout.strip()
        if actual != sha:
            raise Rejected('Public module commit differs from the pinned SHA.')
    except subprocess.CalledProcessError:
        raise Rejected('Could not fetch the pinned public modules.') from None

    def inspect(directory, root=False):
        directory = directory.resolve()
        if directory in visited:
            return
        if not (directory.is_relative_to(source) or directory.is_relative_to(module_source)):
            raise Rejected('Module source escapes the approved checkouts.')
        visited.add(directory)
        if any(file.is_symlink() for file in directory.iterdir()):
            raise Rejected('Symbolic links are not permitted in Terraform roots.')
        if list(directory.glob('*.tf.json')) or list(directory.glob('*override.tf*')):
            raise Rejected('JSON and override Terraform definitions are not permitted.')
        files = list(directory.glob('*.tf'))
        if not files:
            raise Rejected('Terraform root is empty.')
        if root:
            lock = directory / '.terraform.lock.hcl'
            if not lock.is_file() or hashlib.sha256(lock.read_bytes()).hexdigest() != lock_digest:
                raise Rejected('Provider lock file differs from the trusted lock file.')
        for file in files:
            document = parse(file)
            reject_executors(document)
            if document.get('ephemeral') or document.get('action'):
                raise Rejected('Unapproved Terraform data or executor blocks.')
            for data in document.get('data', []):
                if set(data) != {'cloudflare_rulesets'}:
                    raise Rejected('Unapproved Terraform data or executor blocks.')
            for provider in document.get('provider', []):
                if list(provider) != ['cloudflare'] or provider['cloudflare']:
                    raise Rejected('Provider overrides are not permitted.')
            for terraform in document.get('terraform', []):
                for providers in terraform.get('required_providers', []):
                    if set(providers) != {'cloudflare'} or providers['cloudflare'] != {
                        'source': 'cloudflare/cloudflare', 'version': '= ' + config['provider_version']
                    }:
                        raise Rejected('Provider is not pinned to the trusted Cloudflare version.')
                for backend in terraform.get('backend', []):
                    if backend != {'s3': {}}:
                        raise Rejected('Backend must use private S3-compatible configuration.')
            for resources in document.get('resource', []):
                if not set(resources).issubset(RESOURCES):
                    raise Rejected('Resource type is not allowed.')
            for modules in document.get('module', []):
                for module in modules.values():
                    location = module.get('source', '')
                    if not isinstance(location, str):
                        raise Rejected('Terraform module source is invalid.')
                    expected = r'git::https://github\.com/haturatu/cftf\.git//modules/([a-z0-9-]+)\?ref=' + sha
                    match = re.fullmatch(expected, location)
                    if match:
                        inspect(module_source / 'modules' / match.group(1))
                    elif directory.is_relative_to(module_source) and location.startswith(('./', '../')):
                        inspect(directory / location)
                    else:
                        raise Rejected('Only pinned public modules are permitted.')
    try:
        for root in config['roots']:
            inspect(source / root['directory'], root=True)
    finally:
        temp.cleanup()


def inspect_plan(plan):
    allowed = {'create', 'read', 'update', 'no-op', 'forget'}
    for resource in plan.get('resource_changes', []):
        actions = set(resource.get('change', {}).get('actions', []))
        if not actions or not actions <= allowed:
            raise Rejected('The saved plan contains a deletion or replacement.')
    if plan.get('errored'):
        raise Rejected('The saved plan is not applicable.')
