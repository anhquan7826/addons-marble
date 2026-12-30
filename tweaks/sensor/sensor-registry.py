#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Generate default SSC registry files with matching firmware metadata."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sensors', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--generator', nargs=argparse.REMAINDER, default=['sscregistrygen'],
                        help='generator command and its launcher arguments (must come last)')
    args = parser.parse_args()
    if not args.generator:
        parser.error('--generator requires a command')
    epoch = int(os.environ.get('SOURCE_DATE_EPOCH', '1'))
    configs = sorted((args.sensors / 'config').glob('*.json'))
    if not configs:
        parser.error('sensor configuration directory is empty')
    args.output.mkdir(parents=True)
    index = {'owner': 'NA'}
    for config in configs:
        os.utime(config, (epoch, epoch))
        index['/vendor/etc/sensors/config/' + config.name] = {'type': 'int', 'ver': '0', 'data': str(epoch)}
    subprocess.run([*args.generator, '-p', 'MTP', '-s', '591', str(args.sensors / 'config'), str(args.output)], check=True)
    (args.output / 'sns_reg_config').write_text(json.dumps({'sns_reg_config': index}, indent=2) + '\n')
    shutil.copyfile(args.sensors / 'sns_reg_version', args.output / 'sns_reg_version')
    (args.output / 'sensors_registry').touch()


if __name__ == '__main__':
    main()
