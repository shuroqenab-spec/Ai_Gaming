"""Offline Vosk transcription for Godot's 16-bit PCM WAV recordings."""
from array import array
import io
import json
from pathlib import Path
import sys
import threading
import wave

MODEL_PATH = Path(__file__).resolve().parent / "models" / "vosk-model-small-en-us-0.15"
_model = None
_model_lock = threading.Lock()


def _get_model():
    global _model
    with _model_lock:
        if _model is None:
            from vosk import Model, SetLogLevel
            SetLogLevel(-1)
            if not MODEL_PATH.is_dir():
                raise FileNotFoundError("Local Vosk model not installed")
            _model = Model(str(MODEL_PATH))
        return _model


def _mono_16k(wav_bytes):
    with wave.open(io.BytesIO(wav_bytes), "rb") as wav:
        channels, width, rate = wav.getnchannels(), wav.getsampwidth(), wav.getframerate()
        if width != 2 or channels not in (1, 2) or rate <= 0 or wav.getcomptype() != "NONE":
            raise ValueError("Expected mono or stereo 16-bit PCM WAV")
        samples = array("h", wav.readframes(wav.getnframes()))
    if sys.byteorder != "little":
        samples.byteswap()
    if channels == 2:
        samples = array("h", ((samples[i] + samples[i + 1]) // 2
                              for i in range(0, len(samples) - 1, 2)))
    if rate != 16000 and samples:
        count = len(samples) * 16000 // rate
        output = array("h")
        for i in range(count):
            pos = i * rate / 16000
            left = int(pos)
            fraction = pos - left
            right = min(left + 1, len(samples) - 1)
            output.append(round(samples[left] * (1 - fraction) + samples[right] * fraction))
        samples = output
    if sys.byteorder != "little":
        samples.byteswap()
    return samples.tobytes()


def transcribe(wav_bytes):
    from vosk import KaldiRecognizer
    pcm = _mono_16k(wav_bytes)
    recognizer = KaldiRecognizer(_get_model(), 16000)
    parts = []
    for offset in range(0, len(pcm), 8000):
        if recognizer.AcceptWaveform(pcm[offset:offset + 8000]):
            parts.append(json.loads(recognizer.Result()).get("text", ""))
    parts.append(json.loads(recognizer.FinalResult()).get("text", ""))
    return " ".join(part for part in parts if part).strip()
