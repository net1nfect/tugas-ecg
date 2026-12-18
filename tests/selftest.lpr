program selftest;
{ Uji cepat logika DSP tanpa GUI (opsional, untuk verifikasi).
  Jalankan: fpc -Fu../src selftest.lpr  lalu ./selftest data.csv 150 }

{$mode objfpc}{$H+}

uses
  SysUtils, Classes, Math, uDSP, uECGData;

var
  d: TECGData;
  cfg: TQRSConfig;
  res: TQRSResult;
  i: Integer;
  fs: Double;
begin
  if ParamCount < 1 then
  begin
    Writeln('pakai: selftest file.csv [fs]');
    Halt(1);
  end;
  d := TECGData.Create;
  res := nil;
  try
    d.LoadCSV(ParamStr(1));
    if ParamCount >= 2 then fs := StrToFloat(ParamStr(2)) else fs := d.Fs;
    d.Fs := fs;
    Writeln(Format('N=%d  fs=%.3f Hz  durasi=%.2f s', [d.N, d.Fs, d.Duration]));
    cfg := DefaultQRSConfig(d.Fs);
    if ParamCount >= 3 then cfg.PreMav := StrToIntDef(ParamStr(3), cfg.PreMav);
    if ParamCount >= 4 then cfg.ThresholdFrac := StrToFloat(ParamStr(4));
    res := DetectHeartRate(d.Signal, d.Fs, cfg);
    Writeln(Format('BPF %.1f-%.1f Hz  M=%d  envMav=%d  thr=%.4f',
      [cfg.Fc1, cfg.Fc2, cfg.FirM, cfg.EnvMav, res.Threshold]));
    Writeln(Format('beat=%d  HR(median)=%.1f bpm  HR(mean)=%.1f bpm  SDNN=%.0f ms',
      [Length(res.Peaks), res.HRMedian, res.HRMean, res.SDNN]));
    for i := 0 to Min(9, High(res.RR)) do
      Writeln(Format('  beat %d: t=%.3f s  RR=%.3f s  HR=%.1f bpm',
        [i + 1, res.Peaks[i] / d.Fs, res.RR[i], res.HRInst[i]]));
    Writeln(Format('f dominan All ECG: %.2f Hz', [DominantFreq(d.Signal, d.Fs, 0.5, 40)]));
  finally
    res.Free;
    d.Free;
  end;
end.
