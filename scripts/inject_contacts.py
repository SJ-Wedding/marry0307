#!/usr/bin/env python3
"""배포할 때 index.html 의 {{사람.항목}} 자리표시자를 실제 연락처로 바꿉니다.

사용법:  CONTACTS='{...json...}' python3 scripts/inject_contacts.py <입력 html> <출력 html>
- 값은 GitHub Secrets(CONTACTS)에서 오며, 저장소에는 실제 번호가 올라가지 않습니다.
- phone 이 비어 있으면 그 사람의 '전화하기' 버튼만, account 가 비어 있으면 그 계좌 줄만 사라집니다.
- JSON 형식이 틀렸거나 항목이 없으면 오류를 내고 중단합니다(잘못된 값이 배포되지 않도록).
"""
import json, os, re, sys

PEOPLE = ['groom', 'groom_father', 'groom_mother', 'bride', 'bride_father', 'bride_mother']
FIELDS = ['phone', 'bank', 'account']


def fail(msg):
    print('::error::' + msg)
    sys.exit(1)


def main(src, dst):
    raw = os.environ.get('CONTACTS', '').strip()
    if not raw:
        fail('CONTACTS 비밀 값이 비어 있습니다. 저장소 Settings > Secrets and variables > Actions 에서 CONTACTS 를 등록해 주세요.')
    try:
        data = json.loads(raw)
    except json.JSONDecodeError as e:
        fail('CONTACTS 가 올바른 JSON 이 아닙니다 (%s 번째 줄 %s 번째 글자 근처). 쉼표·따옴표를 확인해 주세요.' % (e.lineno, e.colno))
    if not isinstance(data, dict):
        fail('CONTACTS 는 { ... } 형태의 JSON 이어야 합니다.')
    for p in PEOPLE:
        if p not in data or not isinstance(data[p], dict):
            fail('CONTACTS 에 "%s" 항목이 없습니다.' % p)
        for f in FIELDS:
            if f not in data[p] or not isinstance(data[p][f], str):
                fail('CONTACTS 의 "%s" 에 "%s" 값(문자열)이 없습니다. 비워두려면 "" 로 적어 주세요.' % (p, f))

    html = open(src, encoding='utf-8').read()
    lines = html.split('\n')
    out = []
    for line in lines:
        # 계좌가 비어 있으면 그 줄(계좌 행) 전체를 제거
        m = re.search(r'\{\{(\w+)\.account\}\}', line)
        if m and 'acct-row' in line and not data[m.group(1)]['account'].strip():
            continue
        # 전화번호가 비어 있으면 전화 버튼만 제거
        def drop_call(mm):
            return '' if not data[mm.group(1)]['phone'].strip() else mm.group(0)
        line = re.sub(r'<a class="heart-call" href="tel:\{\{(\w+)\.phone\}\}".*?</a>', drop_call, line)
        out.append(line)
    html = '\n'.join(out)

    def tel_digits(mm):
        digits = re.sub(r'[^0-9+]', '', data[mm.group(1)]['phone'])
        return 'tel:' + digits
    html = re.sub(r'tel:\{\{(\w+)\.phone\}\}', tel_digits, html)

    def plain(mm):
        return data[mm.group(1)][mm.group(2)].strip()
    html = re.sub(r'\{\{(\w+)\.(phone|bank|account)\}\}', plain, html)

    left = re.findall(r'\{\{[^}]*\}\}', html)
    if left:
        fail('치환되지 않은 자리표시자가 남았습니다: ' + ', '.join(sorted(set(left))))
    open(dst, 'w', encoding='utf-8').write(html)
    print('연락처 치환 완료 (전화 %d건, 계좌 %d건)' % (
        sum(1 for p in PEOPLE if data[p]['phone'].strip()),
        sum(1 for p in PEOPLE if data[p]['account'].strip())))


if __name__ == '__main__':
    if len(sys.argv) != 3:
        fail('사용법: inject_contacts.py <입력> <출력>')
    main(sys.argv[1], sys.argv[2])
