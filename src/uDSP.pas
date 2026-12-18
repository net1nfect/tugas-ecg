unit uDSP;
{ Unit pemrosesan sinyal murni Pascal (tanpa GUI) - Delphi & FPC/Lazarus.
  DFT/FFT, MAV, squaring, FIR LPF/HPF/BPF/BSF + window, filtfilt, deteksi puncak. }

{$IFDEF FPC}
  {$MODE OBJFPC}{$H+}
{$ENDIF}

interface

uses
  SysUtils, Math;

type
  TDoubleArray = array of Double;
  TIntArray    = array of Integer;

  TFilterKind = (ftLPF, ftHPF, ftBPF, ftBSF);
  TWindowKind = (wkRect, wkBartlett, wkHann, wkHamming, wkBlackman);

const
  FilterKindNames : array[TFilterKind] of string =
    ('Low Pass (LPF)', 'High Pass (HPF)', 'Band Pass (BPF)', 'Band Stop (BSF)');
  WindowKindNames : array[TWindowKind] of string =
    ('Rectangular', 'Bartlett', 'Hanning', 'Hamming', 'Blackman');

function  VecAlloc(const n: Integer): TDoubleArray;
function  VecCopy(const x: TDoubleArray): TDoubleArray;
function  VecMean(const x: TDoubleArray): Double;
function  VecMax(const x: TDoubleArray): Double;
function  VecMin(const x: TDoubleArray): Double;
function  VecStdDev(const x: TDoubleArray): Double;
function  VecPercentile(const x: TDoubleArray; p: Double): Double;
function  VecArgMax(const x: TDoubleArray; a, b: Integer): Integer;
function  VecAbsMax(const x: TDoubleArray; a, b: Integer): Integer;
function  NextPow2(n: Integer): Integer;

function  MovingAverage(const x: TDoubleArray; m: Integer): TDoubleArray;
function  Squaring(const x: TDoubleArray): TDoubleArray;
function  ConvolveSame(const x, h: TDoubleArray): TDoubleArray;
function  FiltFilt(const x, h: TDoubleArray): TDoubleArray;

function  WindowCoef(w: TWindowKind; k, taps1: Integer): Double;
function  DesignFIR(kind: TFilterKind; fc1, fc2, fs: Double;
                    m: Integer; w: TWindowKind): TDoubleArray;

procedure DFTMagnitude(const x: TDoubleArray; fs: Double;
                       out Freq, Mag: TDoubleArray);
procedure FFTMagnitude(const x: TDoubleArray; fs: Double;
                       out Freq, Mag: TDoubleArray);
function  DominantFreq(const x: TDoubleArray; fs, fLo, fHi: Double): Double;
function  FindPeaksAbove(const env: TDoubleArray; threshold: Double;
                         minDist: Integer): TIntArray;
function  IntsToDoubles(const a: TIntArray): TDoubleArray;

implementation

function IntsToDoubles(const a: TIntArray): TDoubleArray;
var
  i: Integer;
begin
  Result := VecAlloc(Length(a));
  for i := 0 to High(a) do Result[i] := a[i];
end;

function VecAlloc(const n: Integer): TDoubleArray;
begin
  SetLength(Result, n);
  if n > 0 then FillChar(Result[0], n * SizeOf(Double), 0);
end;

function VecCopy(const x: TDoubleArray): TDoubleArray;
begin
  Result := VecAlloc(Length(x));
  if Length(x) > 0 then Move(x[0], Result[0], Length(x) * SizeOf(Double));
end;

function VecMean(const x: TDoubleArray): Double;
var i, n: Integer;
begin
  Result := 0; n := Length(x);
  if n = 0 then Exit;
  for i := 0 to n - 1 do Result := Result + x[i];
  Result := Result / n;
end;

function VecMax(const x: TDoubleArray): Double;
var i: Integer;
begin
  Result := 0; if Length(x) = 0 then Exit;
  Result := x[0];
  for i := 1 to High(x) do if x[i] > Result then Result := x[i];
end;

function VecMin(const x: TDoubleArray): Double;
var i: Integer;
begin
  Result := 0; if Length(x) = 0 then Exit;
  Result := x[0];
  for i := 1 to High(x) do if x[i] < Result then Result := x[i];
end;

function VecStdDev(const x: TDoubleArray): Double;
var i, n: Integer; mu: Double;
begin
  Result := 0; n := Length(x);
  if n < 2 then Exit;
  mu := VecMean(x);
  for i := 0 to n - 1 do Result := Result + Sqr(x[i] - mu);
  Result := Sqrt(Result / (n - 1));
end;

function VecArgMax(const x: TDoubleArray; a, b: Integer): Integer;
var i: Integer;
begin
  if Length(x) = 0 then begin Result := -1; Exit; end;
  if a < 0 then a := 0;
  if b > High(x) then b := High(x);
  Result := a;
  for i := a + 1 to b do if x[i] > x[Result] then Result := i;
end;

function VecAbsMax(const x: TDoubleArray; a, b: Integer): Integer;
var i: Integer;
begin
  if Length(x) = 0 then begin Result := -1; Exit; end;
  if a < 0 then a := 0;
  if b > High(x) then b := High(x);
  Result := a;
  for i := a + 1 to b do if Abs(x[i]) > Abs(x[Result]) then Result := i;
end;

procedure SortVec(var v: TDoubleArray; lo, hi: Integer);
var i, j: Integer; pivot, tmp: Double;
begin
  while lo < hi do
  begin
    if hi - lo < 8 then
    begin
      for i := lo + 1 to hi do
      begin
        tmp := v[i]; j := i - 1;
        while (j >= lo) and (v[j] > tmp) do begin v[j + 1] := v[j]; Dec(j); end;
        v[j + 1] := tmp;
      end;
      Exit;
    end;
    pivot := v[(lo + hi) div 2];
    i := lo; j := hi;
    while i <= j do
    begin
      while v[i] < pivot do Inc(i);
      while v[j] > pivot do Dec(j);
      if i <= j then
      begin
        tmp := v[i]; v[i] := v[j]; v[j] := tmp;
        Inc(i); Dec(j);
      end;
    end;
    if (j - lo) < (hi - i) then begin SortVec(v, lo, j); lo := i; end
    else begin SortVec(v, i, hi); hi := j; end;
  end;
end;

function VecPercentile(const x: TDoubleArray; p: Double): Double;
var v: TDoubleArray; idx: Integer;
begin
  Result := 0;
  if Length(x) = 0 then Exit;
  v := VecCopy(x);
  SortVec(v, 0, High(v));
  if p <= 0 then begin Result := v[0]; Exit; end;
  if p >= 1 then begin Result := v[High(v)]; Exit; end;
  idx := Round(p * High(v));
  Result := v[idx];
end;

function NextPow2(n: Integer): Integer;
begin
  Result := 1;
  while Result < n do Result := Result * 2;
end;

function MovingAverage(const x: TDoubleArray; m: Integer): TDoubleArray;
var i, n, cnt, mlo: Integer; acc: Double;
begin
  n := Length(x);
  if (n = 0) or (m <= 0) then begin Result := VecCopy(x); Exit; end;
  if m > n then m := n;
  Result := VecAlloc(n);
  acc := 0;
  for i := 0 to n - 1 do
  begin
    acc := acc + x[i];
    mlo := i - m;
    if mlo >= 0 then acc := acc - x[mlo];
    cnt := i + 1;
    if cnt > m then cnt := m;
    Result[i] := acc / cnt;
  end;
end;

function Squaring(const x: TDoubleArray): TDoubleArray;
var i: Integer;
begin
  Result := VecAlloc(Length(x));
  for i := 0 to High(x) do Result[i] := Sqr(x[i]);
end;

function ConvolveSame(const x, h: TDoubleArray): TDoubleArray;
var i, k, n, M, idx: Integer; acc: Double;
begin
  n := Length(x);
  Result := VecAlloc(n);
  if (n = 0) or (Length(h) = 0) then Exit;
  M := (Length(h) - 1) div 2;
  for i := 0 to n - 1 do
  begin
    acc := 0;
    for k := 0 to High(h) do
    begin
      idx := i + k - M;
      if idx < 0 then
      begin
        if i = 0 then idx := 0 else idx := Abs(idx);
      end
      else if idx > n - 1 then
        idx := 2 * (n - 1) - idx;
      if (idx >= 0) and (idx < n) then acc := acc + h[k] * x[idx];
    end;
    Result[i] := acc;
  end;
end;

function FiltFilt(const x, h: TDoubleArray): TDoubleArray;
var i, n: Integer; fwd, rev: TDoubleArray;
begin
  n := Length(x);
  if n = 0 then begin Result := nil; Exit; end;
  fwd := ConvolveSame(x, h);
  SetLength(rev, n);
  for i := 0 to n - 1 do rev[i] := fwd[n - 1 - i];
  fwd := ConvolveSame(rev, h);
  Result := VecAlloc(n);
  for i := 0 to n - 1 do Result[i] := fwd[n - 1 - i];
end;

function WindowCoef(w: TWindowKind; k, taps1: Integer): Double;
var a: Double;
begin
  if taps1 <= 0 then begin Result := 1; Exit; end;
  a := 2 * Pi * k / taps1;
  case w of
    wkRect:     Result := 1;
    wkBartlett: Result := 1 - Abs(2 * k / taps1 - 1);
    wkHann:     Result := 0.5 - 0.5 * Cos(a);
    wkHamming:  Result := 0.54 - 0.46 * Cos(a);
    wkBlackman: Result := 0.42 - 0.5 * Cos(a) + 0.08 * Cos(2 * a);
  else
    Result := 1;
  end;
end;

function DesignFIR(kind: TFilterKind; fc1, fc2, fs: Double;
                   m: Integer; w: TWindowKind): TDoubleArray;
var k, taps1: Integer; d, wc1, wc2, hd: Double;
begin
  if m < 1 then m := 1;
  if fs <= 0 then fs := 1;
  taps1 := 2 * m;
  Result := VecAlloc(taps1 + 1);

  wc1 := 2 * Pi * fc1 / fs;
  wc2 := 2 * Pi * fc2 / fs;

  for k := 0 to taps1 do
  begin
    d := k - m;
    if Abs(d) < 1e-12 then
      hd := (wc2 - wc1) / Pi
    else
      hd := (Sin(wc2 * d) - Sin(wc1 * d)) / (Pi * d);

    case kind of
      ftHPF:
        begin
          if Abs(d) < 1e-12 then hd := 1 - wc1 / Pi
          else hd := (Sin(Pi * d) - Sin(wc1 * d)) / (Pi * d);
        end;
      ftBSF:
        begin
          if Abs(d) < 1e-12 then hd := 1 - (wc2 - wc1) / Pi
          else hd := -((Sin(wc2 * d) - Sin(wc1 * d)) / (Pi * d));
        end;
    end;

    Result[k] := hd * WindowCoef(w, k, taps1);
  end;
end;

procedure FFTMagnitude(const x: TDoubleArray; fs: Double;
                       out Freq, Mag: TDoubleArray);
var
  n, n2, i, j, k, len, half, bitrev: Integer;
  tr, ti, ur, ui, wr, wi, wpr, wpi, theta, mu, tmp: Double;
  re, im: TDoubleArray;
begin
  n := Length(x);
  n2 := NextPow2(Max(n, 2));
  SetLength(re, n2);
  SetLength(im, n2);
  FillChar(re[0], n2 * SizeOf(Double), 0);
  FillChar(im[0], n2 * SizeOf(Double), 0);
  mu := VecMean(x);
  for i := 0 to n - 1 do re[i] := x[i] - mu;

  j := 0;
  for i := 0 to n2 - 2 do
  begin
    if i < j then
    begin
      tmp := re[i]; re[i] := re[j]; re[j] := tmp;
      tmp := im[i]; im[i] := im[j]; im[j] := tmp;
    end;
    bitrev := n2 shr 1;
    while (bitrev > 0) and (j >= bitrev) do
    begin
      j := j - bitrev;
      bitrev := bitrev shr 1;
    end;
    j := j + bitrev;
  end;

  len := 2;
  while len <= n2 do
  begin
    theta := -2 * Pi / len;
    wpr := Cos(theta);
    wpi := Sin(theta);
    i := 0;
    while i < n2 do
    begin
      wr := 1; wi := 0;
      for k := 0 to (len div 2) - 1 do
      begin
        ur := re[i + k];
        ui := im[i + k];
        tr := re[i + k + len div 2] * wr - im[i + k + len div 2] * wi;
        ti := re[i + k + len div 2] * wi + im[i + k + len div 2] * wr;
        re[i + k] := ur + tr;
        im[i + k] := ui + ti;
        re[i + k + len div 2] := ur - tr;
        im[i + k + len div 2] := ui - ti;
        tmp := wr * wpr - wi * wpi;
        wi := wr * wpi + wi * wpr;
        wr := tmp;
      end;
      i := i + len;
    end;
    len := len * 2;
  end;

  half := n2 div 2;
  SetLength(Freq, half + 1);
  SetLength(Mag, half + 1);
  for k := 0 to half do
  begin
    Freq[k] := k * fs / n2;
    Mag[k]  := Sqrt(Sqr(re[k]) + Sqr(im[k])) / n;
  end;
end;

procedure DFTMagnitude(const x: TDoubleArray; fs: Double;
                       out Freq, Mag: TDoubleArray);
var k, i, n, half: Integer; nc, ns, mu: Double;
begin
  n := Length(x);
  Freq := nil; Mag := nil;
  if n = 0 then Exit;
  half := n div 2;
  SetLength(Freq, half + 1);
  SetLength(Mag, half + 1);
  mu := VecMean(x);
  for k := 0 to half do
  begin
    nc := 0; ns := 0;
    for i := 0 to n - 1 do
    begin
      nc := nc + Cos(2 * Pi * k * i / n) * (x[i] - mu);
      ns := ns - Sin(2 * Pi * k * i / n) * (x[i] - mu);
    end;
    Freq[k] := k * fs / n;
    Mag[k]  := Sqrt(Sqr(nc) + Sqr(ns)) / n;
  end;
end;

function DominantFreq(const x: TDoubleArray; fs, fLo, fHi: Double): Double;
var f, m: TDoubleArray; i, best: Integer;
begin
  Result := 0;
  if Length(x) < 8 then Exit;
  if Length(x) <= 512 then DFTMagnitude(x, fs, f, m)
  else FFTMagnitude(x, fs, f, m);
  best := -1;
  for i := 0 to High(f) do
    if (f[i] >= fLo) and (f[i] <= fHi) then
      if (best < 0) or (m[i] > m[best]) then best := i;
  if best >= 0 then Result := f[best];
end;

function FindPeaksAbove(const env: TDoubleArray; threshold: Double;
                        minDist: Integer): TIntArray;
var i, cnt: Integer;
begin
  Result := nil;
  cnt := 0;
  if Length(env) < 3 then Exit;
  SetLength(Result, Length(env) div 2 + 2);
  for i := 1 to High(env) - 1 do
  begin
    if (env[i] > threshold) and (env[i] >= env[i - 1]) and (env[i] > env[i + 1]) then
    begin
      if (cnt = 0) or (i - Result[cnt - 1] > minDist) then
      begin
        Result[cnt] := i;
        Inc(cnt);
      end
      else if env[i] > env[Result[cnt - 1]] then
        Result[cnt - 1] := i;
    end;
  end;
  SetLength(Result, cnt);
end;

end.
