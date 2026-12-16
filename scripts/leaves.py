#!/usr/bin/env python3
"""Validate an allocation file and print leaf preimage fields."""

import json
import re
import sys

ADDRESS = re.compile(r'^0x[0-9a-fA-F]{40}$')


def load(path):
    with open(path, 'r', encoding='utf-8') as handle:
        data = json.load(handle)
    if not isinstance(data, list) or not data:
        raise SystemExit('allocation file must hold a non-empty list')
    return data


def normalise(rows):
    seen = set()
    out = []
    for row in rows:
        index = int(row['index'])
        account = row['account']
        amount = int(row['amount'])
        if index in seen:
            raise SystemExit(f'duplicate index {index}')
        if not ADDRESS.match(account):
            raise SystemExit(f'bad address at index {index}')
        if amount <= 0:
            raise SystemExit(f'non-positive amount at index {index}')
        seen.add(index)
        out.append((index, account, amount))
    return sorted(out)


def main(argv):
    if len(argv) != 2:
        raise SystemExit('usage: leaves.py allocations.json')
    rows = normalise(load(argv[1]))
    print('index,account,amount')
    for index, account, amount in rows:
        print(f'{index},{account},{amount}')
    print(f'entries={len(rows)} total={sum(row[2] for row in rows)}')
    print('leaf = keccak256(abi.encodePacked(index, account, amount))')


if __name__ == '__main__':
    main(sys.argv)
