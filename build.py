#!/usr/bin/env python3
"""Writes the game guides, the Vietnamese pages and sitemap.xml. Edit index.html and this file, then run: python3 build.py"""
import datetime, html, json, pathlib
ROOT = pathlib.Path(__file__).parent
SITE, REPO = 'https://silent9669.github.io/Gachapon/', 'https://github.com/silent9669/Gachapon'
T = {
  'en': dict(home='Gachapon', demo='Demo', install='Install', download='Download for Mac', source='View on GitHub', other='Tiếng Việt', runs='How it runs', setup='How to play {g} on a Mac', settings='Best settings to start with', faq='Questions', more='Other games on Mac', guide='{g} on Mac', date='Date', avg='Average FPS', low='Slowest moments',
    legal='Gachapon is free software under the GPL 3.0. It is unofficial and not affiliated with HoYoverse (COGNOSPHERE) or Apple. Game names, art and trademarks belong to their owners.', issue='Report a problem', alt='{g} in Gachapon on a Mac',
    steps=['<a href="{r}/releases/latest">Download Gachapon</a>, open the disk image and drag it to Applications. You need an Apple Silicon Mac (M1 or later) with macOS 27 or later.',
      'Apple hasn’t notarized Gachapon, so macOS blocks it the first time. Go to System Settings, then Privacy &amp; Security, and click Open Anyway.',
      'Pick {g} and click Install. Gachapon downloads the Windows version from HoYoverse’s own servers and checks every file.',
      'Click Set Up &amp; Play. Gachapon installs Wine and the graphics layer the game needs, then starts it. Sign in inside the game as usual.'],
    safe=('Can I get banned for playing {g} on a Mac?', 'It’s possible. {g} needs community workarounds for its anti-cheat to run under Wine, and HoYoverse doesn’t support that. If that worries you, try a new account first. Gachapon never asks for your password.'),
    intel=('Does {g} run on an Intel Mac?', 'Not with Gachapon. It needs Apple Silicon and macOS 27. On an Intel Mac, look at cloud gaming or Windows through Boot Camp.'),
    free=('Is Gachapon free?', 'Yes. It’s open source under the GPL 3.0, with no ads and no paid version.')),
  'vi': dict(home='Gachapon', demo='Dùng thử', install='Cài đặt', download='Tải cho Mac', source='Xem trên GitHub', other='English', runs='Game chạy thế nào', setup='Cách chơi {g} trên Mac', settings='Cài đặt nên dùng lúc đầu', faq='Câu hỏi thường gặp', more='Game khác trên Mac', guide='{g} trên Mac', date='Ngày', avg='FPS trung bình', low='Lúc chậm nhất',
    legal='Gachapon là phần mềm tự do theo giấy phép GPL 3.0. Đây là dự án không chính thức, không liên kết với HoYoverse (COGNOSPHERE) hay Apple. Tên game, hình ảnh và thương hiệu thuộc về chủ sở hữu của chúng.', issue='Báo lỗi', alt='{g} trong Gachapon trên máy Mac',
    steps=['<a href="{r}/releases/latest">Tải Gachapon</a>, mở tệp vừa tải và kéo ứng dụng vào Applications. Bạn cần máy Mac Apple Silicon (M1 trở lên) với macOS 27 trở lên.',
      'Apple chưa công chứng Gachapon nên macOS sẽ chặn ở lần mở đầu tiên. Vào Cài đặt Hệ thống, chọn Quyền riêng tư &amp; Bảo mật rồi nhấn Vẫn mở.',
      'Chọn {g} và nhấn Cài đặt. Gachapon tải bản Windows từ máy chủ chính thức của HoYoverse và kiểm tra từng tệp.',
      'Nhấn Thiết lập &amp; Chơi. Gachapon cài Wine và lớp đồ họa mà game cần rồi mở game. Bạn đăng nhập trong game như bình thường.'],
    safe=('Chơi {g} trên Mac có bị khóa tài khoản không?', 'Có thể. Để chạy qua Wine, {g} cần các giải pháp của cộng đồng cho hệ thống chống gian lận, và HoYoverse không hỗ trợ việc này. Nếu lo ngại, hãy thử với một tài khoản mới trước. Gachapon không bao giờ hỏi mật khẩu của bạn.'),
    intel=('Mac Intel có chơi được {g} không?', 'Không chơi được bằng Gachapon, vì ứng dụng cần Apple Silicon và macOS 27. Với Mac Intel, bạn có thể thử chơi qua đám mây hoặc cài Windows bằng Boot Camp.'),
    free=('Gachapon có miễn phí không?', 'Có. Đây là phần mềm mã nguồn mở theo giấy phép GPL 3.0, không quảng cáo và không có bản trả phí.')),
}
ZZZ = [('2026-12-16', 66, 46), ('2026-12-17', 87, 46), ('2026-12-18', 78, 47), ('2026-12-19', 50, 34), ('2026-12-24', 76, 53), ('2026-12-24', 108, 89), ('2026-12-25', 85, 33), ('2026-12-26', 88, 50)]
GAMES = {
  'zenless-zone-zero-mac': dict(id='zzz', name='Zenless Zone Zero', short='ZZZ', rows=ZZZ,
    en=dict(title='How to Play Zenless Zone Zero (ZZZ) on Mac | Gachapon', desc='Zenless Zone Zero has no Mac version, but it runs on Apple Silicon. Free setup guide, measured FPS on an M3 Pro and the best ZZZ settings for Mac.',
      lead='HoYoverse doesn’t make a Mac version of Zenless Zone Zero. The Windows version still runs on Apple Silicon, and Gachapon sets it up for you, free.',
      runs=['We measured these sessions on a MacBook with an M3 Pro and 36 GB of memory, using D3DMetal, DirectX 12 and a 120 FPS limit. The last column is the frame rate the game held 90% of the time.', 'Big fights are the hard part: they are limited by the graphics chip. Graphics settings differ between these sessions, and some used frame generation, which raises the number.'],
      settings=['Use D3DMetal with DirectX 12. In our sessions it was clearly faster than DirectX 11.', 'Turn on Super Resolution (FSR, Quality) before you lower the resolution. Heavy fights are limited by the graphics chip, so they should gain the most.', 'Play in full screen, so macOS can turn on Game Mode.', 'Not sure? Play one session, then click Optimize. Gachapon picks settings from the frame rate it measured.'],
      faq=[('Can you use a controller in ZZZ on Mac?', 'Yes. We play with a DualSense over Bluetooth or USB. In Automatic mode ZZZ shows Xbox buttons on a DualSense, because that is how vibration works there.'), ('What are CrossArch and FEX?', 'Two experimental ways to run ZZZ without Rosetta. They are in beta. In our sessions so far they were slower than Rosetta, so start with the default.')]),
    vi=dict(title='Cách chơi Zenless Zone Zero (ZZZ) trên Mac | Gachapon', desc='Zenless Zone Zero chưa có bản cho Mac nhưng vẫn chạy được trên Apple Silicon. Hướng dẫn cài miễn phí, FPS đo trên M3 Pro và cài đặt ZZZ phù hợp cho Mac.',
      lead='HoYoverse không làm bản Zenless Zone Zero cho Mac. Bản Windows vẫn chạy được trên Apple Silicon, và Gachapon thiết lập sẵn cho bạn, miễn phí.',
      runs=['Các phiên này được đo trên MacBook M3 Pro, bộ nhớ 36 GB, dùng D3DMetal, DirectX 12 và giới hạn 120 FPS. Cột cuối là tốc độ khung hình mà game giữ được trong 90% thời gian.', 'Các trận đánh lớn là lúc nặng nhất, vì khi đó chip đồ họa chạy hết sức. Cài đặt đồ họa giữa các phiên khác nhau, và một số phiên có bật tạo khung hình nên con số cao hơn.'],
      settings=['Dùng D3DMetal với DirectX 12. Trong các phiên của chúng tôi, nó nhanh hơn hẳn DirectX 11.', 'Bật Siêu phân giải (FSR, Chất lượng) trước khi giảm độ phân giải. Các trận đánh nặng bị giới hạn bởi chip đồ họa nên sẽ được lợi nhiều nhất.', 'Chơi toàn màn hình để macOS bật được Chế độ trò chơi.', 'Chưa chắc nên chọn gì? Hãy chơi một phiên rồi nhấn Tối ưu. Gachapon chọn cài đặt theo tốc độ khung hình đã đo.'],
      faq=[('Chơi ZZZ trên Mac bằng tay cầm được không?', 'Được. Chúng tôi chơi bằng DualSense qua Bluetooth hoặc USB. Ở chế độ Tự động, ZZZ hiện nút Xbox trên DualSense, vì đó là cách để tay cầm rung.'), ('CrossArch và FEX là gì?', 'Là hai cách thử nghiệm để chạy ZZZ mà không cần Rosetta, hiện ở bản beta. Trong các phiên của chúng tôi, chúng vẫn chậm hơn Rosetta, nên bạn hãy bắt đầu với lựa chọn mặc định.')])),
  'genshin-impact-mac': dict(id='genshin', name='Genshin Impact', short='Genshin',
    en=dict(title='How to Play Genshin Impact on Mac (Apple Silicon) | Gachapon', desc='Genshin Impact has no official Mac version. Play the full PC version on an M1 or later Mac with a free app: install steps, best settings and ban risk.',
      lead='There is no official Genshin Impact for Mac. Gachapon runs the full PC version on Apple Silicon, with no Windows, no virtual machine and no streaming.',
      runs=['Genshin Impact runs with both graphics layers in Gachapon: Apple’s D3DMetal and the open-source DXMT. We haven’t published measured frame rates for it yet. When you quit the game, Gachapon shows the frame rate it measured on your own Mac.'],
      settings=['Start with D3DMetal and a 60 FPS limit, which is the game’s own maximum.', 'Play in full screen, so macOS can turn on Game Mode.', 'Try Surround Sound with headphones. It’s off by default.', 'Want more than 60 FPS? The frame-rate unlock is off by default, because it changes the running game and adds to the ban risk. Gachapon warns you before you turn it on.'],
      faq=[('Is this better than GeForce NOW or PlayCover?', 'It depends. GeForce NOW streams the game, so it needs a fast connection but no disk space, and works on older Macs. PlayCover runs the iOS version. Gachapon runs the PC version on your Mac, with its graphics settings.'), ('Can I use my existing account?', 'Yes. You sign in inside the game, on the same server, and your progress is there. Read the ban risk above first.')]),
    vi=dict(title='Cách chơi Genshin Impact trên Mac (Apple Silicon) | Gachapon', desc='Genshin Impact không có bản chính thức cho Mac. Chơi bản PC đầy đủ trên Mac M1 trở lên bằng ứng dụng miễn phí: cách cài, cài đặt nên dùng và rủi ro khóa tài khoản.',
      lead='Genshin Impact không có bản chính thức cho Mac. Gachapon chạy bản PC đầy đủ trên Apple Silicon, không cần Windows, máy ảo hay chơi qua đám mây.',
      runs=['Genshin Impact chạy được với cả hai lớp đồ họa trong Gachapon: D3DMetal của Apple và DXMT mã nguồn mở. Chúng tôi chưa công bố số đo khung hình cho game này. Khi bạn thoát game, Gachapon cho biết tốc độ khung hình đo được trên chính máy của bạn.'],
      settings=['Bắt đầu với D3DMetal và giới hạn 60 FPS, cũng là mức tối đa của game.', 'Chơi toàn màn hình để macOS bật được Chế độ trò chơi.', 'Thử âm thanh vòm khi đeo tai nghe. Tính năng này tắt theo mặc định.', 'Muốn hơn 60 FPS? Mở khóa khung hình tắt theo mặc định, vì nó can thiệp vào game đang chạy và làm tăng rủi ro khóa tài khoản. Gachapon cảnh báo trước khi bạn bật.'],
      faq=[('Cách này có tốt hơn GeForce NOW hay PlayCover không?', 'Tùy nhu cầu. GeForce NOW truyền game qua mạng nên cần đường truyền nhanh, nhưng không tốn dung lượng và chạy được trên máy cũ. PlayCover chạy bản iOS. Gachapon chạy bản PC ngay trên máy Mac, với đầy đủ cài đặt đồ họa của bản PC.'), ('Tôi dùng tài khoản hiện có được không?', 'Được. Bạn đăng nhập trong game, chọn đúng máy chủ là thấy tiến trình cũ. Hãy đọc phần rủi ro khóa tài khoản ở trên trước.')])),
  'honkai-star-rail-mac': dict(id='starrail', name='Honkai: Star Rail', short='Star Rail',
    en=dict(title='How to Play Honkai: Star Rail on Mac | Gachapon', desc='Honkai: Star Rail has no Mac version. Run the PC version on an Apple Silicon Mac with a free launcher: install steps, 120 FPS and best settings.',
      lead='Honkai: Star Rail isn’t made for the Mac. Gachapon runs the PC version on Apple Silicon and handles installing, updating and starting it.',
      runs=['Honkai: Star Rail runs with both graphics layers in Gachapon: Apple’s D3DMetal and the open-source DXMT. We haven’t published measured frame rates for it yet. When you quit the game, Gachapon shows the frame rate it measured on your own Mac.'],
      settings=['Start with D3DMetal, a 60 FPS limit and Medium graphics.', 'Play in full screen, so macOS can turn on Game Mode.', 'For 120 FPS, change any graphics option once inside the game, quit, then turn on 120 FPS in the game’s settings in Gachapon.', 'After one session, click Optimize to let Gachapon pick settings from the frame rate it measured.'],
      faq=[('How do I get 120 FPS in Star Rail on Mac?', 'Turn on 120 FPS in Gachapon. It changes the game’s own saved graphics setting, not the running game. Your Mac needs a 120 Hz display to show it.'), ('Can I see my Warp history?', 'Yes. Open Warp records in the game once. Gachapon then shows your pulls, pity and 5-stars per banner, and keeps them on your Mac.')]),
    vi=dict(title='Cách chơi Honkai: Star Rail trên Mac | Gachapon', desc='Honkai: Star Rail chưa có bản cho Mac. Chạy bản PC trên Mac Apple Silicon bằng trình khởi chạy miễn phí: cách cài, 120 FPS và cài đặt nên dùng.',
      lead='Honkai: Star Rail không có bản dành cho Mac. Gachapon chạy bản PC trên Apple Silicon, lo luôn việc cài đặt, cập nhật và mở game.',
      runs=['Honkai: Star Rail chạy được với cả hai lớp đồ họa trong Gachapon: D3DMetal của Apple và DXMT mã nguồn mở. Chúng tôi chưa công bố số đo khung hình cho game này. Khi bạn thoát game, Gachapon cho biết tốc độ khung hình đo được trên chính máy của bạn.'],
      settings=['Bắt đầu với D3DMetal, giới hạn 60 FPS và đồ họa Trung bình.', 'Chơi toàn màn hình để macOS bật được Chế độ trò chơi.', 'Để có 120 FPS, hãy đổi một tùy chọn đồ họa bất kỳ trong game, thoát game, rồi bật 120 FPS trong cài đặt của game ở Gachapon.', 'Sau một phiên chơi, nhấn Tối ưu để Gachapon chọn cài đặt theo tốc độ khung hình đã đo.'],
      faq=[('Làm sao để chơi Star Rail 120 FPS trên Mac?', 'Bật 120 FPS trong Gachapon. Ứng dụng đổi cài đặt đồ họa mà game đã lưu, không can thiệp vào game đang chạy. Máy Mac cần màn hình 120 Hz để thấy khác biệt.'), ('Tôi xem lịch sử Bước Nhảy được không?', 'Được. Mở lịch sử Bước Nhảy trong game một lần. Sau đó Gachapon hiện số lượt quay, pity và 5 sao theo từng banner, và lưu chúng trên máy của bạn.')])),
  'petit-planet-mac': dict(id='petitplanet', name='Petit Planet', short='Petit Planet',
    en=dict(title='How to Play Petit Planet on Mac | Gachapon', desc='Petit Planet is out on PC, iOS and Android, not Mac. Play the PC version on an Apple Silicon Mac: free setup guide and FPS measured on an M3 Pro.',
      lead='Petit Planet came out on PC, iOS and Android, but not on the Mac. The PC version runs well on Apple Silicon with Gachapon.',
      runs=['On a MacBook with an M3 Pro and 36 GB of memory, with D3DMetal and a 60 FPS limit, six of our seven measured sessions averaged 55 to 61 FPS. The very first one averaged 33 FPS.'],
      settings=['Use D3DMetal with a 60 FPS limit.', 'Play in full screen, so macOS can turn on Game Mode.', 'Expect the first session to be slower than the next ones.', 'Change graphics inside the game. Gachapon can’t read Petit Planet’s own graphics settings yet.'],
      faq=[('Is Petit Planet coming to Mac?', 'HoYoverse hasn’t announced a Mac version. It launched on PC, iOS and Android on 4 December 2026.'), ('Can I continue my phone save on the Mac?', 'Sign in with the same HoYoverse account and pick the same server.')]),
    vi=dict(title='Cách chơi Petit Planet trên Mac | Gachapon', desc='Petit Planet có trên PC, iOS và Android nhưng không có cho Mac. Chơi bản PC trên Mac Apple Silicon: hướng dẫn cài miễn phí và FPS đo trên M3 Pro.',
      lead='Petit Planet đã ra mắt trên PC, iOS và Android, nhưng không có cho Mac. Bản PC chạy tốt trên Apple Silicon với Gachapon.',
      runs=['Trên MacBook M3 Pro, bộ nhớ 36 GB, dùng D3DMetal và giới hạn 60 FPS, sáu trong bảy phiên chúng tôi đo đạt trung bình 55 đến 61 FPS. Riêng phiên đầu tiên chỉ đạt 33 FPS.'],
      settings=['Dùng D3DMetal với giới hạn 60 FPS.', 'Chơi toàn màn hình để macOS bật được Chế độ trò chơi.', 'Phiên đầu tiên có thể chậm hơn các phiên sau.', 'Chỉnh đồ họa ngay trong game. Gachapon chưa đọc được cài đặt đồ họa của Petit Planet.'],
      faq=[('Petit Planet có ra bản Mac không?', 'HoYoverse chưa công bố bản cho Mac. Game ra mắt trên PC, iOS và Android ngày 4 tháng 12 năm 2026.'), ('Tôi chơi tiếp dữ liệu trên điện thoại được không?', 'Hãy đăng nhập cùng tài khoản HoYoverse và chọn đúng máy chủ.')])),
}
def address(lang, slug=''): return SITE + ('vi/' if lang == 'vi' else '') + (slug + '/' if slug else '')
def links(slug=''): return '\n'.join(f'<link rel="alternate" hreflang="{code}" href="{address(lang, slug)}">' for code, lang in (('en', 'en'), ('vi', 'vi'), ('x-default', 'en')))
def table(t, lang, rows):
    day = lambda d: '/'.join(d.split('-')[::-1]) if lang == 'vi' else f'{int(d[8:])} Dec {d[:4]}'
    return f'<table><thead><tr><th scope="col">{t["date"]}</th><th scope="col">{t["avg"]}</th><th scope="col">{t["low"]}</th></tr></thead><tbody>' + ''.join(f'<tr><th scope="row"><time datetime="{d}">{day(d)}</time></th><td><i style="--v:{a}"></i>{a}</td><td>{l}</td></tr>' for d, a, l in rows) + '</tbody></table>'
def guide(slug, lang):
    g, t = GAMES[slug], T[lang]; c = g[lang]; up = '../../' if lang == 'vi' else '../'; other = 'en' if lang == 'vi' else 'vi'; home = address(lang)
    say = lambda s: s.replace('{g}', g['name']).replace('{r}', REPO)
    paras = lambda items: ''.join(f'<p>{i}</p>' for i in items)
    faq = ''.join(f'<h3>{say(q)}</h3><p>{say(a)}</p>' for q, a in [t['safe'], *c['faq'], t['intel'], t['free']])
    crumbs = json.dumps({'@context': 'https://schema.org', '@type': 'BreadcrumbList', 'itemListElement': [{'@type': 'ListItem', 'position': 1, 'name': 'Gachapon', 'item': home}, {'@type': 'ListItem', 'position': 2, 'name': say(t['guide']), 'item': address(lang, slug)}]}, ensure_ascii=False)
    more = ''.join(f'<li><a href="../{s}/">{t["guide"].replace("{g}", o["name"])}</a></li>' for s, o in GAMES.items() if s != slug)
    github = '<svg class="gh" viewBox="0 0 16 16" aria-hidden="true"><path fill="currentColor" d="M8 0c4.42 0 8 3.58 8 8a8.013 8.013 0 0 1-5.45 7.59c-.4.08-.55-.17-.55-.38 0-.27.01-1.13.01-2.2 0-.75-.25-1.23-.54-1.48 1.78-.2 3.65-.88 3.65-3.95 0-.88-.31-1.59-.82-2.15.08-.2.36-1.02-.08-2.12 0 0-.67-.22-2.2.82-.64-.18-1.32-.27-2-.27-.68 0-1.36.09-2 .27-1.53-1.03-2.2-.82-2.2-.82-.44 1.1-.16 1.92-.08 2.12-.51.56-.82 1.28-.82 2.15 0 3.06 1.86 3.75 3.64 3.95-.23.2-.44.55-.51 1.07-.46.21-1.61.55-2.33-.66-.15-.24-.6-.83-1.23-.82-.67.01-.27.38.01.53.34.19.73.9.82 1.13.16.45.68 1.31 2.69.94 0 .67.01 1.3.01 1.49 0 .21-.15.45-.55.38A7.995 7.995 0 0 1 0 8c0-4.42 3.58-8 8-8Z"/></svg>'
    e = html.escape
    return f'''<!doctype html>
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{e(c["title"])}</title>
<meta name="description" content="{e(c["desc"])}">
<meta name="theme-color" content="#3E3E82">
<meta property="og:title" content="{e(c["title"])}">
<meta property="og:description" content="{e(c["desc"])}">
<meta property="og:type" content="article">
<meta property="og:url" content="{address(lang, slug)}">
<meta property="og:image" content="{SITE}img/social-preview.png">
<meta name="twitter:card" content="summary_large_image">
<link rel="canonical" href="{address(lang, slug)}">
{links(slug)}
<link rel="icon" type="image/png" href="{up}img/icon.png">
<link rel="apple-touch-icon" href="{up}img/icon.png">
<link rel="preload" href="{up}fonts/dela.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="{up}style.css">
<script type="application/ld+json">{crumbs}</script>
</head>
<body class="guide">
<header class="nav">
  <a class="brand" href="{'../' }"><img src="{up}img/icon.png" width="512" height="512" alt="">Gachapon</a>
  <nav aria-label="Main"><a href="../#pop">{t["demo"]}</a><a href="../#install">{t["install"]}</a><a href="{'../../' + slug + '/' if lang == 'vi' else '../vi/' + slug + '/'}" hreflang="{other}" lang="{other}">{t["other"]}</a><a class="pill" href="{REPO}">{github}GitHub</a></nav>
</header>
<main>
<div class="top"><div class="wrap">
  <div><h1>{say(t["setup"])}</h1><p>{c["lead"]}</p><a class="button" href="{REPO}/releases/latest">{t["download"]}</a></div>
  <div class="mac"><div class="lid"><div class="screen"><div class="bar" aria-hidden="true"><img src="{up}img/icon.png" width="512" height="512" alt="">Gachapon</div><div class="app"><img src="{up}img/app/{g["id"]}.webp" width="2400" height="1500" alt="{e(say(t["alt"]))}" fetchpriority="high"><video id="clip" muted loop playsinline preload="none" aria-hidden="true" data-src="{up}video/{g["id"]}.mp4"></video><i class="lights" aria-hidden="true"></i></div></div></div><div class="deck" aria-hidden="true"></div></div>
</div></div>
<article class="wrap">
  <ol class="steps">{''.join(f'<li><p>{say(s)}</p></li>' for s in t['steps'])}</ol>
  <section><h2>{t["runs"]}</h2><div>{paras(c["runs"][:1])}{table(t, lang, g["rows"]) if "rows" in g else ''}{paras(c["runs"][1:])}</div></section>
  <section><h2>{t["settings"]}</h2><ul>{''.join(f'<li>{s}</li>' for s in c['settings'])}</ul></section>
  <section><h2>{t["faq"]}</h2><div>{faq}</div></section>
  <section><h2>{t["more"]}</h2><ul class="more">{more}</ul></section>
</article>
</main>
<footer><div class="wrap"><div class="cols"><p>{t["legal"]}</p><p><a href="{REPO}">GitHub</a><br><a href="{REPO}/issues">{t["issue"]}</a></p></div></div></footer>
<script>if(!matchMedia('(prefers-reduced-motion: reduce)').matches&&!navigator.connection?.saveData)addEventListener('load',()=>{{const v=document.getElementById('clip');v.src=v.dataset.src;v.play().then(()=>v.classList.add('on')).catch(()=>{{}});new IntersectionObserver(([e])=>e.isIntersecting?v.play().catch(()=>{{}}):v.pause()).observe(v)}})</script>
</body>
</html>
'''
# The Vietnamese home page is index.html with these texts replaced; a text that changed there stops the build.
VI = [
  ('<html lang="en">', '<html lang="vi">'),
  ('<title>Play Genshin Impact, Zenless Zone Zero &amp; Star Rail on Mac | Gachapon</title>', '<title>Chơi Genshin Impact, Zenless Zone Zero, Star Rail trên Mac | Gachapon</title>'),
  ('A free, native Mac launcher for Genshin Impact, Honkai: Star Rail, Zenless Zone Zero, Honkai Impact 3rd and Petit Planet on Apple Silicon.', 'Ứng dụng Mac miễn phí để cài và chơi Genshin Impact, Honkai: Star Rail, Zenless Zone Zero, Honkai Impact 3rd và Petit Planet trên Apple Silicon.'),
  ('content="Play HoYoverse games on your Mac. Free, native and open source."', 'content="Chơi game HoYoverse trên Mac. Miễn phí và mã nguồn mở."'),
  (f'<link rel="canonical" href="{SITE}">', f'<link rel="canonical" href="{SITE}vi/">'), (f'og:url" content="{SITE}"', f'og:url" content="{SITE}vi/"'),
  ('<a href="#pop">Demo</a><a href="#install">Install</a><a href="vi/" hreflang="vi" lang="vi">Tiếng Việt</a>', '<a href="#pop">Dùng thử</a><a href="#install">Cài đặt</a><a href="../" hreflang="en" lang="en">English</a>'),
  ('Play Genshin Impact, Honkai: Star Rail, Zenless Zone Zero, Honkai Impact 3rd and Petit Planet on your Apple Silicon Mac. Free, for macOS 27 or later.', 'Chơi Genshin Impact, Honkai: Star Rail, Zenless Zone Zero, Honkai Impact 3rd và Petit Planet trên Mac Apple Silicon. Miễn phí, cho macOS 27 trở lên.'),
  ('</svg>Download for Mac</a>', '</svg>Tải cho Mac</a>'), ('</svg>View on GitHub</a>', '</svg>Xem trên GitHub</a>'), ('>Download for Mac</a></li>', '>Tải cho Mac</a></li>'),
  ('aria-label="Turn the crank"', 'aria-label="Quay cần gạt"'),
  ('<h2 id="pop-title">Five games, one Mac app</h2><p>Install, update and play from the same window.</p>', '<h2 id="pop-title">Năm game, một ứng dụng</h2><p>Cài đặt, cập nhật và chơi trong cùng một cửa sổ.</p>'), ('>Pause demo<', '>Tạm dừng<'),
  ('>Install Gachapon</h2>', '>Cài đặt Gachapon</h2>'),
  ('<h3>Download it</h3><p>Open the disk image and drag Gachapon to Applications.</p>', '<h3>Tải về</h3><p>Mở tệp vừa tải và kéo Gachapon vào Applications.</p>'),
  ('<h3>Let macOS open it</h3><p>Apple hasn’t notarized Gachapon, so macOS blocks it the first time. Go to System Settings, then Privacy &amp; Security, and click Open Anyway.</p>', '<h3>Cho macOS mở ứng dụng</h3><p>Apple chưa công chứng Gachapon nên macOS sẽ chặn ở lần mở đầu tiên. Vào Cài đặt Hệ thống, chọn Quyền riêng tư &amp; Bảo mật rồi nhấn Vẫn mở.</p>'),
  ('<h3>Pick a game</h3><p>Choose a folder and graphics, then install. If you already have the game, point Gachapon to it.</p>', '<h3>Chọn game</h3><p>Chọn thư mục và đồ họa rồi cài đặt. Nếu đã có sẵn game, bạn chỉ cần chỉ cho Gachapon thư mục đó.</p>'),
  ('>Or use Homebrew<', '>Hoặc dùng Homebrew<'), ('>Copy commands<', '>Sao chép lệnh<'),
  ('Is it safe for my account?', 'Có an toàn cho tài khoản không?'),
  ('There is a risk. To run on a Mac, these games need community workarounds for their anti-cheat. HoYoverse doesn’t support that, and an account could be banned. If that worries you, try a new account first.', 'Có rủi ro. Để chạy trên Mac, các game này cần giải pháp của cộng đồng cho hệ thống chống gian lận. HoYoverse không hỗ trợ việc này và tài khoản có thể bị khóa. Nếu lo ngại, hãy thử với một tài khoản mới trước.'),
  ('Gachapon never asks for your password. Features that change the game itself are off until you turn them on.', 'Gachapon không bao giờ hỏi mật khẩu của bạn. Các tính năng can thiệp vào game đều tắt cho đến khi bạn bật.'),
  ('<h2>Questions</h2>', '<h2>Câu hỏi thường gặp</h2>'),
  ('Can you play Genshin Impact, ZZZ and Star Rail on a Mac?', 'Mac có chơi được Genshin Impact, ZZZ và Star Rail không?'),
  ('HoYoverse doesn’t make Mac versions, but the Windows versions run on Apple Silicon through Wine. Gachapon installs the game, Wine and the graphics layer, then starts it.', 'HoYoverse không làm bản cho Mac, nhưng bản Windows chạy được trên Apple Silicon qua Wine. Gachapon cài game, Wine và lớp đồ họa rồi mở game cho bạn.'),
  ('How fast do the games run?', 'Game chạy nhanh đến mức nào?'),
  ('On an M3 Pro, our Petit Planet sessions held close to 60 FPS, and Zenless Zone Zero averaged 50 to 108 FPS with a 120 FPS limit. The game guides have the details.', 'Trên M3 Pro, các phiên Petit Planet của chúng tôi gần như giữ 60 FPS, còn Zenless Zone Zero đạt trung bình 50 đến 108 FPS với giới hạn 120 FPS. Bài hướng dẫn từng game có thêm chi tiết.'),
  ('Do I need CrossOver, Windows or a virtual machine?', 'Có cần CrossOver, Windows hay máy ảo không?'),
  ('No. Gachapon downloads its own free Wine and keeps it up to date.', 'Không. Gachapon tự tải Wine miễn phí và luôn cập nhật.'),
  ('Does Honkai Impact 3rd work?', 'Honkai Impact 3rd có chạy không?'),
  ('You can install it, but we haven’t confirmed yet that it plays all the way through. If you try it, tell us how it went.', 'Bạn có thể cài, nhưng chúng tôi chưa xác nhận game chạy trọn vẹn. Nếu bạn thử, hãy cho chúng tôi biết kết quả.'),
  ('Which Macs can run it?', 'Máy Mac nào dùng được?'),
  ('Any Mac with Apple Silicon, M1 or later, on macOS 27 or later. Intel Macs aren’t supported.', 'Mọi máy Mac Apple Silicon, từ M1 trở lên, chạy macOS 27 trở lên. Mac Intel không được hỗ trợ.'),
  ('>Turn the crank.<', '>Quay thử đi.<'),
  ('Gachapon is free software under the GPL 3.0. It is unofficial and not affiliated with HoYoverse (COGNOSPHERE) or Apple. Game names, art and trademarks belong to their owners.', T['vi']['legal']),
  ('Derived from <a', 'Dựa trên <a'), ('</a> by deruta74. Built on <a', '</a> của deruta74. Xây dựng trên <a'), ('</a> and Apple’s D3DMetal.', '</a> và D3DMetal của Apple.'), ('>All credits<', '>Toàn bộ ghi công<'),
  ('</svg>Source code<', '</svg>Mã nguồn<'), ('>Report a problem<', '>Báo lỗi<'), ('>All versions<', '>Mọi phiên bản<'),
  *[(f'">{g["name"]} on Mac</a>', f'">{g["name"]} trên Mac</a>') for g in GAMES.values()],
]
def main():
    page = (ROOT / 'index.html').read_text()
    for a, b in VI:
        assert a in page, f'index.html no longer has: {a[:70]}'
        page = page.replace(a, b)
    for folder in ('img/', 'fonts/', 'style.css', 'script.js'):
        page = page.replace(f'"{folder}', f'"../{folder}')
    out = {'vi/index.html': page}
    for slug in GAMES:
        out[f'{slug}/index.html'], out[f'vi/{slug}/index.html'] = guide(slug, 'en'), guide(slug, 'vi')
    today = datetime.date.today().isoformat()
    out['sitemap.xml'] = '<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n' + ''.join(f'<url><loc>{address(l, s)}</loc><lastmod>{today}</lastmod></url>\n' for s in ['', *GAMES] for l in ('en', 'vi')) + '</urlset>\n'
    for path, text in out.items():
        (ROOT / path).parent.mkdir(parents=True, exist_ok=True); (ROOT / path).write_text(text)
main()
