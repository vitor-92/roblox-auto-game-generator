# Sound effects

Synthesized by PilotBlox with FFmpeg (no third-party audio), 48 kHz PCM:

```sh
ffmpeg -f lavfi -i "aevalsrc='0.9*sin(2*PI*(55*t-18*t*t))*exp(-5*t)+0.35*sin(2*PI*110*t)*exp(-9*t):s=48000:d=0.9'" -f lavfi -i "anoisesrc=d=0.25:c=pink:a=0.6:r=48000" -filter_complex "[1]afade=t=out:st=0:d=0.25,lowpass=f=2500[n];[0][n]amix=inputs=2:normalize=0,alimiter=limit=0.95,afade=t=out:st=0.6:d=0.3" -c:a pcm_s16le boom.wav
ffmpeg -f lavfi -i "anoisesrc=d=0.5:c=white:a=0.5:r=48000" -af "bandpass=f=1800:w=1.2,afade=t=in:st=0:d=0.22,afade=t=out:st=0.25:d=0.25,volume=1.6" -c:a pcm_s16le whoosh.wav
ffmpeg -f lavfi -i "aevalsrc='0.6*sin(2*PI*(600*t+2400*t*t))*exp(-22*t):s=48000:d=0.18'" -c:a pcm_s16le pop.wav
ffmpeg -f lavfi -i "aevalsrc='0.22*sin(2*PI*(180*t+260*t*t))*(t/1.3)+0.12*sin(2*PI*(360*t+520*t*t))*(t/1.3):s=48000:d=1.3'" -f lavfi -i "anoisesrc=d=1.3:c=white:a=0.25:r=48000" -filter_complex "[1]highpass=f=3000,afade=t=in:st=0:d=1.25[n];[0][n]amix=inputs=2:normalize=0,afade=t=out:st=1.22:d=0.08" -c:a pcm_s16le riser.wav
```
