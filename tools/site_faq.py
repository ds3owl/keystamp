"""docs/index.html 의 '검색 엔진용 질문 목록'(FAQPage JSON-LD)을 화면에 보이는 Questions 절과 똑같게 다시 쓴다.
화면의 질문과 답을 고친 뒤에 돌린다. 사용: site_faq.py"""
import html, io, json, os, re
P = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'docs', 'index.html')
s = io.open(P, encoding='utf-8').read()
sec = re.search(r'<section class="faq"[^>]*>(.*?)</section>', s, re.S).group(1)
pairs = re.findall(r'<h3>(.*?)</h3><p>(.*?)</p>', sec, re.S)
assert len(pairs) == sec.count('<h3>'), '질문마다 <h3>…</h3><p>…</p> 한 줄이어야 함'


def plain(t):
    t = re.sub(r'\s*<a href="privacy\.html">Privacy</a>\.', '', t)          # 화면 안에서만 뜻이 있는 링크 글자
    t = html.unescape(re.sub(r'<[^>]+>', '', t)).replace('\xa0', ' ')
    return re.sub(r'\s+', ' ', t).strip()


data = {'@context': 'https://schema.org', '@type': 'FAQPage', 'inLanguage': 'en',
        'mainEntity': [{'@type': 'Question', 'name': plain(q), 'acceptedAnswer': {'@type': 'Answer', 'text': plain(a)}} for q, a in pairs]}
block = '<script type="application/ld+json" id="faq-data">\n' + json.dumps(data, ensure_ascii=False, indent=2) + '\n</script>'
old = re.search(r'<script type="application/ld\+json"(?: id="faq(?:-data)?")?>\s*\{\s*"@context": "https://schema.org",\s*"@type": "FAQPage".*?</script>', s, re.S)
s = s[:old.start()] + block + s[old.end():]
io.open(P, 'w', encoding='utf-8', newline='\n').write(s)
print(len(pairs), 'questions')
