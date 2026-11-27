---
name: youtube-transcribe
description: 유튜브 영상이나 음성·영상 파일을 한국어 텍스트로 받아쓰는 스킬. "영상 내용 정리", "음성 인식", "받아쓰기", "자막 뽑아줘", "유튜브 요약", "녹음 텍스트로" 언급 시 사용.
---

# 유튜브·음성 받아쓰기

도구: `tools/yt_transcribe.py` (저장소 루트 기준)

## 순서
1. 필요 패키지: `pip install yt-dlp faster-whisper` (ffmpeg 필요. 없으면 설치)
2. 실행: `python tools/yt_transcribe.py <URL 또는 파일...> --out transcripts`
   - 자막(수동 → 자동생성)이 있으면 자막을 텍스트로 바꾸고, 없으면 오디오를 받아 Whisper로 인식
   - 정확도를 높이려면 `--model medium`, 자막 대신 음성 인식을 쓰려면 `--whisper`
3. 결과 `transcripts/<영상ID>.txt`를 읽고 사용자가 요청한 형태(이벤트 목록, 요약 등)로 정리

## 막힐 때
- **"Sign in to confirm you're not a bot"**: 클라우드 서버 IP는 유튜브가 차단함. 사용자 PC에서 실행하거나 `--cookies-from-browser chrome`을 붙임. 쿠키는 사용자 PC 안에서만 쓰고, 채팅에 붙여 넣게 하지 않음.
- **프록시 403 (클라우드 세션)**: www.youtube.com 말고도 영상 서버(*.googlevideo.com)와 모델 서버(huggingface.co)가 허용돼야 함. 안 되면 사용자 PC에서 실행하도록 안내.
- 사용자가 음성/영상 파일을 직접 올리면 URL 없이 파일 경로로 실행하면 됨 (모델 다운로드만 가능하면 됨).

## 이벤트 정리 용도 (정가거부 등)
받아쓴 내용에서 **카드사/상품명, 혜택 금액, 실적 조건, 응모·이용 기한, 대상 제외 조건(N개월 결제·탈회 이력)**을 표로 뽑음. 사용자는 대부분 카드사·증권사 신규 이력이 있어서 **기존회원·재발급도 참여 가능한 것과 탈회 후 기간 조건**을 따로 표시함.
