#!/usr/bin/env python3
"""유튜브 영상(또는 음성/영상 파일)을 한국어 텍스트로 받아쓰기.

1) URL이면 먼저 유튜브 자막(수동 → 자동생성)을 받아 텍스트로 변환
2) 자막이 없거나 --whisper 지정 시 오디오를 받아 faster-whisper로 음성 인식
결과는 <출력폴더>/<영상ID 또는 파일명>.txt 로 저장 (타임스탬프 포함)

사용 예:
  python yt_transcribe.py https://www.youtube.com/watch?v=AT5LwUQBOsg
  python yt_transcribe.py URL1 URL2 --out transcripts
  python yt_transcribe.py 녹음.m4a --model medium
  python yt_transcribe.py URL --cookies-from-browser chrome   # "봇 아님 확인" 뜰 때
"""
import argparse
import glob
import os
import re
import sys
import tempfile


def vtt_to_text(path):
    """VTT 자막 → '[mm:ss] 문장' 줄 목록 (자동자막의 중복 줄 제거)."""
    lines, last = [], None
    stamp = None
    for raw in open(path, encoding="utf-8"):
        raw = raw.strip()
        m = re.match(r"(\d+):(\d\d):(\d\d)\.\d+\s+-->", raw) or re.match(r"(\d\d):(\d\d)\.\d+\s+-->", raw)
        if m:
            g = [int(x) for x in m.groups()]
            sec = g[0] * 3600 + g[1] * 60 + g[2] if len(g) == 3 else g[0] * 60 + g[1]
            stamp = f"{sec // 60:02d}:{sec % 60:02d}"
            continue
        if not raw or raw.startswith(("WEBVTT", "Kind:", "Language:", "NOTE")) or raw.isdigit():
            continue
        text = re.sub(r"<[^>]+>", "", raw).strip()
        if text and text != last:
            lines.append(f"[{stamp}] {text}" if stamp else text)
            last = text
    return lines


def ydl_opts(base, args):
    if args.cookies_from_browser:
        base["cookiesfrombrowser"] = (args.cookies_from_browser,)
    if args.cookies:
        base["cookiefile"] = args.cookies
    return base


def fetch_subs(url, tmp, args):
    import yt_dlp
    opts = ydl_opts({
        "skip_download": True, "writesubtitles": True, "writeautomaticsub": True,
        "subtitleslangs": ["ko", "ko-orig", "ko.*"], "subtitlesformat": "vtt",
        "outtmpl": os.path.join(tmp, "%(id)s.%(ext)s"), "quiet": True,
    }, args)
    with yt_dlp.YoutubeDL(opts) as y:
        info = y.extract_info(url, download=True)
    files = sorted(glob.glob(os.path.join(tmp, f"{info['id']}*.vtt")))
    return info, (vtt_to_text(files[0]) if files else None)


def fetch_audio(url, tmp, args):
    import yt_dlp
    opts = ydl_opts({
        "format": "bestaudio/best", "outtmpl": os.path.join(tmp, "%(id)s.%(ext)s"), "quiet": True,
    }, args)
    with yt_dlp.YoutubeDL(opts) as y:
        info = y.extract_info(url, download=True)
        return y.prepare_filename(info)


def whisper(path, model_name):
    from faster_whisper import WhisperModel
    print(f"  음성 인식 중 (모델: {model_name}) ... 처음엔 모델 다운로드로 오래 걸릴 수 있어요", flush=True)
    model = WhisperModel(model_name, device="auto", compute_type="int8")
    segs, _ = model.transcribe(path, language="ko", vad_filter=True)
    return [f"[{int(s.start) // 60:02d}:{int(s.start) % 60:02d}] {s.text.strip()}" for s in segs]


def main():
    p = argparse.ArgumentParser(description="유튜브/음성 파일 한국어 받아쓰기")
    p.add_argument("inputs", nargs="+", help="유튜브 URL 또는 로컬 음성/영상 파일")
    p.add_argument("--out", default="transcripts", help="저장 폴더 (기본: transcripts)")
    p.add_argument("--model", default="small", help="whisper 모델: tiny/base/small/medium/large-v3 (클수록 정확·느림)")
    p.add_argument("--whisper", action="store_true", help="자막이 있어도 음성 인식으로 받아쓰기")
    p.add_argument("--cookies-from-browser", help="chrome/edge/firefox 등: 유튜브 봇 확인 우회용 로그인 쿠키")
    p.add_argument("--cookies", help="cookies.txt 경로")
    args = p.parse_args()
    os.makedirs(args.out, exist_ok=True)

    for item in args.inputs:
        print(f"▶ {item}")
        title, lines = os.path.basename(item), None
        with tempfile.TemporaryDirectory() as tmp:
            try:
                if re.match(r"https?://", item):
                    info, lines = (None, None) if args.whisper else fetch_subs(item, tmp, args)
                    key = (info or {}).get("id")
                    title = (info or {}).get("title") or item
                    if lines:
                        print("  자막으로 변환 완료")
                    else:
                        audio = fetch_audio(item, tmp, args)
                        key = os.path.splitext(os.path.basename(audio))[0]
                        lines = whisper(audio, args.model)
                else:
                    key = os.path.splitext(os.path.basename(item))[0]
                    lines = whisper(item, args.model)
            except Exception as e:  # 한 개 실패해도 다음 영상 계속
                print(f"  실패: {e}", file=sys.stderr)
                continue
        out = os.path.join(args.out, f"{key}.txt")
        with open(out, "w", encoding="utf-8") as f:
            f.write(f"# {title}\n# {item}\n\n" + "\n".join(lines) + "\n")
        print(f"  저장: {out} ({len(lines)}줄)")


if __name__ == "__main__":
    main()
