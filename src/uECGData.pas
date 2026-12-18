unit uECGData;
{ Pembacaan CSV alat ECG + pipeline deteksi QRS / perhitungan heart rate.
  Murni Pascal (tanpa GUI) - dipakai bersama oleh Delphi VCL dan Lazarus LCL. }

{$IFDEF FPC}
  {$MODE OBJFPC}{$H+}
{$ENDIF}

interface

uses
  SysUtils, Classes, Math, uDSP;

type
  TQRSConfig = record
    PreMav        : Integer;
    FirM          : Integer;
    Window        : TWindowKind;
    Fc1           : Double;
    Fc2           : Double;
    EnvMav        : Integer;
    ThresholdFrac : Double;
    MinDistSec    : Double;
  end;

  TECGData = class
  public
    FileName    : string;
    N           : Integer;
    Fs          : Double;
    TimeCol     : TDoubleArray;
    Raw         : TDoubleArray;
    Signal      : TDoubleArray;
    FsFromTime  : Double;
    TimeJumps   : Integer;
    HasTimeCol  : Boolean;
    procedure LoadCSV(const fn: string);
    function  TimeAt(i: Integer): Double;
    function  Duration: Double;
  end;

  TQRSResult = class
  public
    Peaks      : TIntArray;
    RR         : TDoubleArray;
    HRInst     : TDoubleArray;
    Filtered   : TDoubleArray;
    Squared    : TDoubleArray;
    Envelope   : TDoubleArray;
    Threshold  : Double;
    HR         : Double;
    HRMedian   : Double;
    HRMean     : Double;
    SDNN       : Double;
    BestRR     : Double;
    constructor Create;
  end;

function DefaultQRSConfig(fs: Double): TQRSConfig;
function DetectHeartRate(const x: TDoubleArray; fs: Double;
                         const cfg: TQRSConfig): TQRSResult;
function ExtractWave(const x: TDoubleArray; fs: Double; peakIdx,
                     count: Integer; tOffset: Double): TDoubleArray;
function NearestPeak(const peaks: TIntArray; idx: Integer): Integer;
function ResultToCSV(const data: TECGData; res: TQRSResult): string;

implementation

constructor TQRSResult.Create;
begin
  inherited Create;
  Peaks := nil; RR := nil; HRInst := nil;
  Filtered := nil; Squared := nil; Envelope := nil;
  HR := 0; HRMedian := 0; HRMean := 0; SDNN := 0; BestRR := 0; Threshold := 0;
end;

function DefaultQRSConfig(fs: Double): TQRSConfig;
var
  nyq: Double;
begin
  Result.PreMav := 3;
  Result.FirM := 20;
  Result.Window := wkHamming;
  nyq := fs / 2;
  if nyq > 18 then
  begin
    Result.Fc1 := 5;
    Result.Fc2 := 15;
  end
  else
  begin
    Result.Fc1 := 2;
    Result.Fc2 := nyq * 0.8;
  end;
  if Result.Fc2 > nyq * 0.9 then Result.Fc2 := nyq * 0.9;
  if Result.Fc1 >= Result.Fc2 then Result.Fc1 := Result.Fc2 / 2;
  Result.EnvMav := Max(2, Round(0.067 * fs));
  Result.ThresholdFrac := 0.15;
  Result.MinDistSec := 0.40;
end;

function TryFloat(const s: string; out v: Double): Boolean;
var
  t: string;
  i: Integer;
begin
  t := Trim(s);
  if t = '' then begin v := 0; Exit(False); end;
  { toleransi angka desimal koma }
  if (Pos('.', t) = 0) and (Pos(',', t) > 0) then
    for i := 1 to Length(t) do
      if t[i] = ',' then t[i] := '.';
  Result := TryStrToFloat(t, v);
end;

procedure TECGData.LoadCSV(const fn: string);
var
  sl: TStringList;
  i, j, col, cnt, firstData, ndt, jumps: Integer;
  line, delim: string;
  fields: TStringList;
  v, dt, med: Double;
  dts: TDoubleArray;
  okTime, okRaw, okSig: Boolean;
  nCols: Integer;
begin
  FileName := fn;
  N := 0; Fs := 0; HasTimeCol := False;
  TimeCol := nil; Raw := nil; Signal := nil;
  FsFromTime := 0; TimeJumps := 0;

  sl := TStringList.Create;
  fields := TStringList.Create;
  try
    sl.LoadFromFile(fn);
    if sl.Count = 0 then Exit;

    { delimiter: titik koma kalau ada, kalau tidak koma }
    delim := ';';
    if Pos(';', sl[0]) = 0 then delim := ',';

    { lewati baris header (mengandung huruf) }
    firstData := 0;
    for i := 0 to sl.Count - 1 do
    begin
      line := Trim(sl[i]);
      if line = '' then Continue;
      if (line[1] >= '0') and (line[1] <= '9') or (line[1] = '-') or (line[1] = '+') then
      begin
        firstData := i;
        Break;
      end;
    end;

    SetLength(TimeCol, sl.Count - firstData);
    SetLength(Raw, sl.Count - firstData);
    SetLength(Signal, sl.Count - firstData);
    cnt := 0;
    for i := firstData to sl.Count - 1 do
    begin
      line := Trim(sl[i]);
      if line = '' then Continue;
      fields.Clear;
      if delim = ';' then
      begin
        { split manual: koma tetap boleh jadi desimal }
        line := StringReplace(line, ';', #9, [rfReplaceAll]);
        fields.Delimiter := #9;
        fields.StrictDelimiter := True;
        fields.DelimitedText := line;
      end
      else
      begin
        fields.Delimiter := ',';
        fields.StrictDelimiter := True;
        fields.DelimitedText := line;
      end;

      nCols := fields.Count;
      if nCols < 1 then Continue;
      okTime := (nCols >= 1) and TryFloat(fields[0], v);
      if okTime then TimeCol[cnt] := v
      else if Fs > 0 then TimeCol[cnt] := cnt / Fs
      else TimeCol[cnt] := cnt;
      okRaw := (nCols >= 2) and TryFloat(fields[1], v);
      if okRaw then Raw[cnt] := v else Raw[cnt] := 0;
      okSig := (nCols >= 3) and TryFloat(fields[2], v);
      if okSig then Signal[cnt] := v else Signal[cnt] := Raw[cnt];
      Inc(cnt);
    end;
    N := cnt;
    SetLength(TimeCol, N);
    SetLength(Raw, N);
    SetLength(Signal, N);
    HasTimeCol := (N >= 3);
  finally
    fields.Free;
    sl.Free;
  end;

  { estimasi fs dari kolom waktu: median delta t }
  if (N >= 3) and HasTimeCol then
  begin
    ndt := N - 1;
    SetLength(dts, ndt);
    for i := 0 to ndt - 1 do dts[i] := TimeCol[i + 1] - TimeCol[i];
    med := VecPercentile(dts, 0.5);
    jumps := 0;
    for i := 0 to ndt - 1 do
      if dts[i] > 5 * med then Inc(jumps);
    TimeJumps := jumps;
    if med > 0 then FsFromTime := 1 / med else FsFromTime := 0;
    { kalau kolom waktu lompat-lompat, nilainya tidak bisa dipercaya }
    if (FsFromTime >= 40) and (FsFromTime <= 5000) and (jumps < ndt div 4) then
      Fs := FsFromTime
    else
      Fs := 150;   { default alat ECG, bisa diubah di GUI }
  end
  else
    Fs := 150;
end;

function TECGData.TimeAt(i: Integer): Double;
begin
  Result := i / Fs;
end;

function TECGData.Duration: Double;
begin
  if Fs > 0 then Result := N / Fs else Result := 0;
end;

function NearestPeak(const peaks: TIntArray; idx: Integer): Integer;
var
  i, best: Integer;
  d: Double;
begin
  Result := -1;
  best := MaxInt;
  for i := 0 to High(peaks) do
  begin
    d := Abs(peaks[i] - idx);
    if d < best then
    begin
      best := Round(d);
      Result := i;
    end;
  end;
end;

function InsertInt(var a: TIntArray; value, pos: Integer): Boolean;
var
  n: Integer;
begin
  n := Length(a);
  if (pos < 0) or (pos > n) then Exit(False);
  SetLength(a, n + 1);
  if pos < n then
    Move(a[pos], a[pos + 1], (n - pos) * SizeOf(Integer));
  a[pos] := value;
  Result := True;
end;

function DetectHeartRate(const x: TDoubleArray; fs: Double;
                         const cfg: TQRSConfig): TQRSResult;
var
  i, m, minDist: Integer;
  y, h, f: TDoubleArray;
  env, sq: TDoubleArray;
  thr, rrSum, rrMed, medH, medD, gap: Double;
  peaks, rpeaks, sel, dl: TIntArray;
  hgt: TDoubleArray;
  cnt, pass, lo, hi, idx: Integer;
  rr: TDoubleArray;
begin
  Result := TQRSResult.Create;
  if (Length(x) < 16) or (fs <= 0) then Exit;

  { 1. MAV pra-filter }
  y := VecCopy(x);
  if cfg.PreMav > 1 then y := MovingAverage(y, cfg.PreMav);

  { 2. BPF }
  h := DesignFIR(ftBPF, cfg.Fc1, cfg.Fc2, fs, cfg.FirM, cfg.Window);
  f := FiltFilt(y, h);
  Result.Filtered := f;

  { 3. squaring }
  sq := Squaring(f);
  Result.Squared := sq;

  { 4. MAV (integrasi jendela) -> envelope }
  m := cfg.EnvMav;
  if m < 1 then m := 1;
  env := MovingAverage(sq, m);
  Result.Envelope := env;

  { 5. threshold dua tahap:
       - tahap 1 ambang rendah untuk mengumpulkan semua kandidat
       - tahap 2 ambang = fraksi x median tinggi puncak (adaptif ke amplitudo) }
  thr := cfg.ThresholdFrac * VecMax(env);
  Result.Threshold := thr;

  { 6. deteksi puncak envelope (kandidat) }
  minDist := Round(cfg.MinDistSec * fs);
  if minDist < 1 then minDist := 1;
  peaks := FindPeaksAbove(env, 0.5 * thr, Max(1, Round(0.2 * fs)));

  { ambang adaptif dari tinggi puncak kandidat }
  if Length(peaks) >= 3 then
  begin
    SetLength(hgt, Length(peaks));
    for i := 0 to High(peaks) do hgt[i] := env[peaks[i]];
    medH := VecPercentile(hgt, 0.5);
  end;

  { saring kandidat dengan ambang + jarak minimum }
  SetLength(sel, Length(peaks));
  cnt := 0;
  for i := 0 to High(peaks) do
  begin
    if env[peaks[i]] < thr then Continue;
    if (cnt = 0) or (peaks[i] - sel[cnt - 1] > minDist) then
    begin
      sel[cnt] := peaks[i];
      Inc(cnt);
    end
    else if env[peaks[i]] > env[sel[cnt - 1]] then
      sel[cnt - 1] := peaks[i];
  end;
  SetLength(sel, cnt);

  { 6b. search-back: kalau ada celah RR yang jauh lebih panjang dari median,
        cari puncak yang terlewat dengan ambang lebih rendah di dalam celah itu }
  if Length(sel) >= 3 then
  begin
    SetLength(dl, Length(sel) - 1);
    for i := 0 to High(dl) do dl[i] := sel[i + 1] - sel[i];
    medD := VecPercentile(IntsToDoubles(dl), 0.5);
    for pass := 1 to 2 do
    begin
      for i := 0 to High(sel) - 1 do
      begin
        gap := sel[i + 1] - sel[i];
        if gap > 1.6 * medD then
        begin
          lo := sel[i] + minDist;
          hi := sel[i + 1] - minDist;
          if hi > lo then
          begin
            idx := VecArgMax(env, lo, hi);
            if (idx >= 0) and (env[idx] > 0.35 * thr) then
            begin
              InsertInt(sel, idx, i + 1);
              Break;
            end;
          end;
        end;
      end;
      if Length(sel) < 3 then Break;
      SetLength(dl, Length(sel) - 1);
      for i := 0 to High(dl) do dl[i] := sel[i + 1] - sel[i];
      medD := VecPercentile(IntsToDoubles(dl), 0.5);
    end;
  end;

  peaks := sel;

  { 7. refinement: cari puncak R asli (|BPF| maksimum) sekitar envelope }
  SetLength(rpeaks, Length(peaks));
  for i := 0 to High(peaks) do
    rpeaks[i] := VecAbsMax(f, peaks[i] - Round(0.12 * fs), peaks[i] + Round(0.12 * fs));
  Result.Peaks := rpeaks;

  { 8. RR + HR }
  if Length(rpeaks) >= 2 then
  begin
    SetLength(rr, Length(rpeaks) - 1);
    for i := 0 to High(rr) do rr[i] := (rpeaks[i + 1] - rpeaks[i]) / fs;
    Result.RR := rr;
    SetLength(Result.HRInst, Length(rr));
    rrSum := 0;
    for i := 0 to High(rr) do
    begin
      Result.HRInst[i] := 60 / rr[i];
      rrSum := rrSum + rr[i];
    end;
    rrMed := VecPercentile(rr, 0.5);
    Result.BestRR := rrMed;
    Result.HRMedian := 60 / rrMed;
    Result.HRMean := 60 / (rrSum / Length(rr));
    Result.HR := Result.HRMedian;   { nilai utama: tahan terhadap beat yang terlewat }
    Result.SDNN := VecStdDev(rr) * 1000;
  end;
end;

function ExtractWave(const x: TDoubleArray; fs: Double; peakIdx,
                     count: Integer; tOffset: Double): TDoubleArray;
var
  start, i: Integer;
begin
  Result := VecAlloc(count);
  if (Length(x) = 0) or (fs <= 0) then Exit;
  start := peakIdx + Round(tOffset * fs);
  for i := 0 to count - 1 do
    if (start + i >= 0) and (start + i <= High(x)) then
      Result[i] := x[start + i];
end;

function ResultToCSV(const data: TECGData; res: TQRSResult): string;
var
  i: Integer;
  sl: TStringList;
begin
  sl := TStringList.Create;
  try
    sl.Add('beat;peak_index;t_peak_s;RR_s;HR_bpm');
    for i := 0 to High(res.RR) do
      sl.Add(Format('%d;%d;%.4f;%.4f;%.2f',
        [i + 1, res.Peaks[i], res.Peaks[i] / data.Fs, res.RR[i], res.HRInst[i]]));
    sl.Add('');
    sl.Add(Format('HR_mean;%.2f', [res.HRMean]));
    sl.Add(Format('HR_median;%.2f', [res.HRMedian]));
    sl.Add(Format('SDNN_ms;%.2f', [res.SDNN]));
    sl.Add(Format('beats;%d', [Length(res.Peaks)]));
    Result := sl.Text;
  finally
    sl.Free;
  end;
end;

end.
