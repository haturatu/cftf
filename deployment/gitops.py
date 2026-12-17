"""Plan and apply one Git-managed target with the same saved Terraform plan."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess

from .cli import command, log, plan_target

ROOT = Path(os.environ.get("CFTF_CONFIG_ROOT", ".")).resolve()
from .errors import Rejected
from .policy import parse, validate_source


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git(*args):
    result = subprocess.run(['git', '-C', str(ROOT), *args], capture_output=True, text=True, check=True)
    return result.stdout.strip()


def main():
    os.umask(0o077)
    parser = argparse.ArgumentParser()
    parser.add_argument('operation', choices=('plan', 'apply'))
    parser.add_argument('--target', required=True)
    parser.add_argument('--directory', type=Path, required=True)
    args = parser.parse_args()
    try:
        data = parse(ROOT / 'deployment/targets.hcl')
        roots = [dict(value, name=name) for block in data['target'] for name, value in block.items()]
        config = {'provider_version': data['provider_version'], 'module_sha': data['module_sha'], 'roots': roots}
        implementation = Path(__file__).resolve().parents[1]
        current = subprocess.run(['git', '-C', str(implementation), 'rev-parse', 'HEAD'], capture_output=True, text=True, check=True).stdout.strip()
        if current != config['module_sha']:
            raise Rejected('Deployment implementation does not match the pinned module SHA.')
        root = next((r for r in config['roots'] if r['name'] == args.target), None)
        if root is None:
            raise Rejected('The requested deployment target is not approved.')
        if git('status', '--porcelain', '--untracked-files=all'):
            raise Rejected('The deployment checkout must be clean.')
        commit = git('rev-parse', 'HEAD')
        validate_source(ROOT, config, digest(Path(__file__).resolve().parents[1] / 'trust/cloudflare.lock.hcl'))
        directory = args.directory.resolve()
        directory.mkdir(mode=0o700, parents=True, exist_ok=True)
        # plan_target expects the selected configuration and shared backend together.
        import shutil
        shutil.copy2(ROOT / 'backend.hcl', directory / 'backend.hcl')
        metadata_file = directory / 'approval.json'
        if args.operation == 'plan':
            result = plan_target(ROOT, root, directory)
            metadata = {'commit': commit, 'target': args.target, 'changed': bool(result)}
            if result:
                working, plan, name = result
                metadata['plan_sha256'] = digest(plan)
                # This file contains private configuration and must remain in the private artifact.
                detail = command(working, ['show', '-no-color', str(plan)], directory, name + '.review', capture=True)
                (directory / 'review.txt').write_bytes(detail.stdout)
            metadata_file.write_text(json.dumps(metadata, sort_keys=True) + '\n')
            log('INFO', 'Saved plan ready for review.' if result else 'No changes.')
            if result:
                log('INFO', 'Plan SHA-256: ' + metadata['plan_sha256'])
        else:
            metadata = json.loads(metadata_file.read_text())
            if metadata.get('commit') != commit or metadata.get('target') != args.target:
                raise Rejected('The saved plan does not match the checkout and target.')
            if not metadata.get('changed'):
                log('INFO', 'No changes to apply.')
                return 0
            plan = directory / (args.target + '.tfplan')
            if digest(plan) != metadata.get('plan_sha256'):
                raise Rejected('The saved plan has changed since review.')
            working = ROOT / root['directory']
            command(working, ['init', '-reconfigure', '-input=false', '-no-color', '-lockfile=readonly',
                '-backend-config=' + str(directory / 'backend.hcl'), '-backend-config=key=' + root['state_key']], directory, args.target + '.init')
            command(working, ['apply', '-input=false', '-no-color', '-lock-timeout=5m', str(plan)], directory, args.target + '.apply')
            log('INFO', 'Reviewed saved plan applied.')
        return 0
    except Rejected as error:
        log('ERROR', str(error))
    except Exception:
        log('ERROR', 'Deployment failed. Review private diagnostics.')
    return 1


if __name__ == '__main__':
    raise SystemExit(main())
