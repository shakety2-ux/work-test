# 유튜브 받아쓰기 도구 (내 PC에서 쓰는 법)

## 1. 한 번만 설치 (Windows)
PowerShell에서:
```
winget install Python.Python.3.12
winget install Gyan.FFmpeg
pip install yt-dlp faster-whisper
```

## 2. 실행
```
python tools\yt_transcribe.py https://www.youtube.com/watch?v=AT5LwUQBOsg
```
- `transcripts\AT5LwUQBOsg.txt`에 타임스탬프가 붙은 텍스트로 저장됩니다.
- 여러 개를 한 번에: URL을 띄어 쓰고 이어서 넣으면 됩니다.
- 자막이 없는 영상은 Whisper가 음성을 인식합니다. 처음 한 번은 모델 다운로드(small 약 500MB) 때문에 오래 걸립니다.
- "봇이 아님을 확인" 오류가 나면 뒤에 `--cookies-from-browser chrome`을 붙이세요.
- 녹음 파일도 됩니다: `python tools\yt_transcribe.py 녹음.m4a`

결과 txt를 Claude에게 붙여 넣으면 이벤트 표로 정리해 드립니다.
