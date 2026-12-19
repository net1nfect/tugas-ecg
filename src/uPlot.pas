unit uPlot;
{ Komponen grafik sederhana berbasis TCanvas.
  Satu-satunya dependensi GUI adalah Graphics, sehingga berjalan di
  Delphi VCL maupun Lazarus LCL tanpa komponen pihak ketiga (tanpa TeeChart). }

{$IFDEF FPC}
  {$MODE OBJFPC}{$H+}
{$ENDIF}

interface

uses
  Classes, SysUtils, Graphics, Math, uDSP,
{$IFDEF FPC}
  Types;
{$ELSE}
  System.Types;
{$ENDIF}

type
  TPlotStyle = (psLine, psStem, psMark);

  TPlotSeries = class
  public
    Name    : string;
    Color   : TColor;
    Width   : Integer;
    Style   : TPlotStyle;
    Visible : Boolean;
    X, Y    : TDoubleArray;
  end;

  TPlot = class
  private
    FSeries   : TList;
    FMarkers  : array of Double;
    FTitle    : string;
    FXLabel   : string;
    FYLabel   : string;
    FXMin, FXMax : Double;
    FYMin, FYMax : Double;
    FAutoY    : Boolean;
    FLastRect : TRect;
    procedure Seg(C: TCanvas; x1, y1, x2, y2: Integer);
    procedure ComputeRange;
    function  GetSeries(i: Integer): TPlotSeries;
    function  GetCount: Integer;
  public
    GridColor   : TColor;
    AxisColor   : TColor;
    BackColor   : TColor;
    MarkerColor : TColor;
    ShowLegend  : Boolean;
    constructor Create;
    destructor  Destroy; override;
    function  AddSeries(const aName: string; aColor: TColor;
                        aWidth: Integer = 1; aStyle: TPlotStyle = psLine): TPlotSeries;
    procedure Clear;
    procedure ClearData;
    procedure AddMarker(x: Double);
    procedure ClearMarkers;
    procedure SetYRange(y0, y1: Double);
    procedure ZoomReset;
    procedure Render(Canvas: TCanvas; const R: TRect);
    function  PixToX(px: Integer): Double;
    function  PixToY(py: Integer): Double;
    function  XToPix(x: Double): Integer;
    function  YToPix(y: Double): Integer;
    function  DataBounds: TRect;
    procedure SaveToFile(const fn: string; W, H: Integer);
    property  Title: string read FTitle write FTitle;
    property  XLabel: string read FXLabel write FXLabel;
    property  YLabel: string read FYLabel write FYLabel;
    property  SeriesCount: Integer read GetCount;
    property  Series[i: Integer]: TPlotSeries read GetSeries;
  end;

implementation

{$IFNDEF FPC}
uses Vcl.Imaging.pngimage;   { Delphi: TPngImage untuk simpan PNG }
{$ENDIF}

constructor TPlot.Create;
begin
  inherited Create;
  FSeries := TList.Create;
  FTitle := ''; FXLabel := ''; FYLabel := '';
  FXMin := 0; FXMax := 1; FYMin := 0; FYMax := 1;
  FAutoY := True;
  GridColor := TColor($00E0E0E0);
  AxisColor := clBlack;
  BackColor := clWhite;
  MarkerColor := clRed;
  ShowLegend := True;
end;

destructor TPlot.Destroy;
begin
  Clear;
  FSeries.Free;
  inherited Destroy;
end;

function TPlot.GetCount: Integer;
begin
  Result := FSeries.Count;
end;

function TPlot.GetSeries(i: Integer): TPlotSeries;
begin
  Result := TPlotSeries(FSeries[i]);
end;

function TPlot.AddSeries(const aName: string; aColor: TColor;
                         aWidth: Integer; aStyle: TPlotStyle): TPlotSeries;
begin
  Result := TPlotSeries.Create;
  Result.Name := aName;
  Result.Color := aColor;
  Result.Width := aWidth;
  Result.Style := aStyle;
  Result.Visible := True;
  FSeries.Add(Result);
  FAutoY := True;
end;

procedure TPlot.Clear;
var
  i: Integer;
begin
  for i := 0 to FSeries.Count - 1 do
    TPlotSeries(FSeries[i]).Free;
  FSeries.Clear;
  ClearMarkers;
end;

procedure TPlot.ClearData;
var
  i: Integer;
begin
  for i := 0 to FSeries.Count - 1 do
  begin
    TPlotSeries(FSeries[i]).X := nil;
    TPlotSeries(FSeries[i]).Y := nil;
  end;
  ClearMarkers;
  FAutoY := True;
end;

procedure TPlot.AddMarker(x: Double);
begin
  SetLength(FMarkers, Length(FMarkers) + 1);
  FMarkers[High(FMarkers)] := x;
end;

procedure TPlot.ClearMarkers;
begin
  FMarkers := nil;
end;

procedure TPlot.SetYRange(y0, y1: Double);
begin
  FYMin := y0; FYMax := y1; FAutoY := False;
end;

procedure TPlot.ZoomReset;
begin
  FAutoY := True;
end;

procedure TPlot.Seg(C: TCanvas; x1, y1, x2, y2: Integer);
begin
  C.MoveTo(x1, y1);
  C.LineTo(x2, y2);
end;

procedure TPlot.ComputeRange;
var
  i, k: Integer;
  s: TPlotSeries;
  lo, hi: Double;
  first, firstX: Boolean;
begin
  first := True;
  firstX := True;
  lo := 0; hi := 1;
  for i := 0 to FSeries.Count - 1 do
  begin
    s := TPlotSeries(FSeries[i]);
    if (not s.Visible) or (Length(s.y) = 0) then Continue;
    for k := 0 to High(s.y) do
    begin
      if first then
      begin
        lo := s.y[k]; hi := s.y[k]; first := False;
      end
      else
      begin
        if s.y[k] < lo then lo := s.y[k];
        if s.y[k] > hi then hi := s.y[k];
      end;
    end;
    if Length(s.x) > 0 then
    begin
      if firstX then
      begin
        FXMin := s.x[0]; FXMax := s.x[High(s.x)]; firstX := False;
      end
      else
      begin
        if s.x[0] < FXMin then FXMin := s.x[0];
        if s.x[High(s.x)] > FXMax then FXMax := s.x[High(s.x)];
      end;
    end;
  end;
  if FAutoY then
  begin
    if first then
    begin
      FYMin := 0; FYMax := 1;
    end
    else if Abs(hi - lo) < 1e-12 then
    begin
      FYMin := lo - 1; FYMax := hi + 1;
    end
    else
    begin
      FYMin := lo - 0.08 * (hi - lo);
      FYMax := hi + 0.08 * (hi - lo);
    end;
  end;
  if Abs(FXMax - FXMin) < 1e-12 then
  begin
    FXMin := 0; FXMax := 1;
  end;
end;

function NiceStep(range: Double; ticks: Integer): Double;
var
  raw, mag, res: Double;
begin
  if range <= 0 then Exit(1);
  raw := range / ticks;
  mag := Power(10, Floor(Log10(raw)));
  res := raw / mag;
  if res < 1.5 then Result := mag
  else if res < 3 then Result := 2 * mag
  else if res < 7 then Result := 5 * mag
  else Result := 10 * mag;
end;

procedure TPlot.Render(Canvas: TCanvas; const R: TRect);
var
  pr, bmp: TBitmap;
  i, k, n, tick: Integer;
  s: TPlotSeries;
  x, y, step, y0pix, py, px, mx, my: Integer;
  xv, yv, fstep: Double;
  lbl: string;
  left, right, top, bottom: Integer;
begin
  FLastRect := R;
  ComputeRange;   { sumbu X selalu dihitung, sumbu Y hanya kalau FAutoY }

  left := R.Left + 74;
  right := R.Right - 16;
  top := R.Top + 30;
  bottom := R.Bottom - 46;

  Canvas.Brush.Color := BackColor;
  Canvas.FillRect(R);

  Canvas.Font.Color := clBlack;
  Canvas.Font.Size := 9;
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Style := [fsBold];
  Canvas.TextOut(R.Left + 8, R.Top + 6, FTitle);
  Canvas.Font.Style := [];

  if (right <= left) or (bottom <= top) then Exit;

  { kotak plot }
  Canvas.Brush.Color := clWhite;
  Canvas.FillRect(Rect(left, top, right, bottom));
  Canvas.Pen.Color := AxisColor;
  Canvas.Brush.Style := bsClear;
  Canvas.Rectangle(left, top, right + 1, bottom + 1);

  { grid vertikal + label X }
  step := 1;
  if FXMax > FXMin then
  begin
    fstep := NiceStep(FXMax - FXMin, 8);
    tick := Round(FXMin / fstep);
    while tick * fstep <= FXMax do
    begin
      xv := tick * fstep;
      px := left + Round((xv - FXMin) / (FXMax - FXMin) * (right - left));
      Canvas.Pen.Color := GridColor;
      Seg(Canvas, px, top, px, bottom);
      Canvas.Pen.Color := AxisColor;
      Seg(Canvas, px, bottom, px, bottom + 4);
      lbl := FormatFloat('#,##0.##', xv);
      Canvas.TextOut(px - Canvas.TextWidth(lbl) div 2, bottom + 7, lbl);
      Inc(tick);
    end;
  end;

  { grid horizontal + label Y }
  if FYMax > FYMin then
  begin
    fstep := NiceStep(FYMax - FYMin, 5);
    tick := Round(FYMin / fstep);
    while tick * fstep <= FYMax do
    begin
      yv := tick * fstep;
      py := bottom - Round((yv - FYMin) / (FYMax - FYMin) * (bottom - top));
      Canvas.Pen.Color := GridColor;
      Seg(Canvas, left, py, right, py);
      Canvas.Pen.Color := AxisColor;
      Seg(Canvas, left - 4, py, left, py);
      lbl := FormatFloat('#,##0.###', yv);
      Canvas.TextOut(left - 8 - Canvas.TextWidth(lbl), py - 7, lbl);
      Inc(tick);
    end;
  end;

  { label sumbu }
  Canvas.TextOut((left + right) div 2 - Canvas.TextWidth(FXLabel) div 2, R.Bottom - 22, FXLabel);
  Canvas.Font.Style := [];
  { label sumbu Y digambar vertikal di tepi kiri }
  if FYLabel <> '' then
  begin
    Canvas.Font.Orientation := 900;
    Canvas.TextOut(R.Left + 6, (top + bottom) div 2 + Canvas.TextWidth(FYLabel) div 2, FYLabel);
    Canvas.Font.Orientation := 0;
  end;

  { garis nol }
  if (FYMin < 0) and (FYMax > 0) then
  begin
    py := bottom - Round((0 - FYMin) / (FYMax - FYMin) * (bottom - top));
    Canvas.Pen.Color := TColor($00A0A0A0);
    Canvas.Pen.Width := 1;
    Seg(Canvas, left, py, right, py);
  end;

  { series digambar ke bitmap seukuran area plot -> clipping otomatis }
  bmp := TBitmap.Create;
  try
    bmp.SetSize(right - left, bottom - top);
    bmp.Canvas.Brush.Color := clWhite;
    bmp.Canvas.FillRect(Rect(0, 0, bmp.Width, bmp.Height));
    y0pix := bottom - Round((0 - FYMin) / (FYMax - FYMin) * (bottom - top)) - top;

    for i := 0 to FSeries.Count - 1 do
    begin
      s := TPlotSeries(FSeries[i]);
      if (not s.Visible) or (Length(s.y) = 0) then Continue;
      bmp.Canvas.Pen.Color := s.Color;
      bmp.Canvas.Pen.Width := s.Width;
      n := Min(Length(s.x), Length(s.y));

      if s.Style = psLine then
      begin
        if n = 1 then
        begin
          bmp.Canvas.Brush.Color := s.Color;
          bmp.Canvas.FillRect(Rect(0, 0, 2, 2));
          Continue;
        end;
        for k := 1 to n - 1 do
        begin
          px := Round((s.x[k - 1] - FXMin) / (FXMax - FXMin) * (right - left));
          py := (bottom - top) - Round((s.y[k - 1] - FYMin) / (FYMax - FYMin) * (bottom - top));
          mx := Round((s.x[k] - FXMin) / (FXMax - FXMin) * (right - left));
          my := (bottom - top) - Round((s.y[k] - FYMin) / (FYMax - FYMin) * (bottom - top));
          Seg(bmp.Canvas, px, py, mx, my);
        end;
      end
      else
      begin
        for k := 0 to n - 1 do
        begin
          px := Round((s.x[k] - FXMin) / (FXMax - FXMin) * (right - left));
          py := (bottom - top) - Round((s.y[k] - FYMin) / (FYMax - FYMin) * (bottom - top));
          if s.Style = psStem then
            Seg(bmp.Canvas, px, y0pix, px, py);
          bmp.Canvas.Brush.Color := s.Color;
          bmp.Canvas.FillRect(Rect(px - 1, py - 1, px + 2, py + 2));
        end;
      end;
    end;
    Canvas.Brush.Style := bsSolid;
    Canvas.Draw(left, top, bmp);
  finally
    bmp.Free;
  end;

  { marker vertikal digambar SETELAH series supaya tidak tertutup bitmap }
  for i := 0 to High(FMarkers) do
  begin
    px := left + Round((FMarkers[i] - FXMin) / (FXMax - FXMin) * (right - left));
    if (px < left) or (px > right) then Continue;
    Canvas.Pen.Color := MarkerColor;
    Canvas.Pen.Width := 1;
    Seg(Canvas, px, top, px, bottom);
  end;

  { legend }
  if ShowLegend and (FSeries.Count > 0) then
  begin
    x := right - 8;
    y := top + 6;
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := TColor($00F8F8F8);
    Canvas.Pen.Color := AxisColor;
    Canvas.Rectangle(right - 150, top + 4, right - 6, top + 8 + 18 * FSeries.Count);
    Canvas.Brush.Style := bsClear;
    for i := 0 to FSeries.Count - 1 do
    begin
      s := TPlotSeries(FSeries[i]);
      Canvas.Pen.Color := s.Color;
      Canvas.Pen.Width := 3;
      Seg(Canvas, right - 142, top + 14 + 18 * i, right - 122, top + 14 + 18 * i);
      Canvas.Pen.Width := 1;
      Canvas.Font.Color := clBlack;
      Canvas.TextOut(right - 118, top + 6 + 18 * i, s.Name);
    end;
  end;
end;

function TPlot.PixToX(px: Integer): Double;
var
  left, right: Integer;
begin
  left := FLastRect.Left + 74;
  right := FLastRect.Right - 16;
  if right = left then Exit(FXMin);
  Result := FXMin + (px - left) / (right - left) * (FXMax - FXMin);
end;

function TPlot.PixToY(py: Integer): Double;
var
  top, bottom: Integer;
begin
  top := FLastRect.Top + 30;
  bottom := FLastRect.Bottom - 46;
  if bottom = top then Exit(FYMin);
  Result := FYMin + (bottom - py) / (bottom - top) * (FYMax - FYMin);
end;

function TPlot.XToPix(x: Double): Integer;
begin
  Result := FLastRect.Left + 74 + Round((x - FXMin) / (FXMax - FXMin) *
            (FLastRect.Right - 16 - (FLastRect.Left + 74)));
end;

function TPlot.YToPix(y: Double): Integer;
begin
  Result := (FLastRect.Bottom - 46) - Round((y - FYMin) / (FYMax - FYMin) *
            ((FLastRect.Bottom - 46) - (FLastRect.Top + 30)));
end;

function TPlot.DataBounds: TRect;
begin
  Result := Rect(Round(FXMin), Round(FYMin), Round(FXMax), Round(FYMax));
end;

procedure TPlot.SaveToFile(const fn: string; W, H: Integer);
var
  bmp: TBitmap;
{$IFNDEF FPC}
  png: TPngImage;
{$ENDIF}
begin
  bmp := TBitmap.Create;
  try
    bmp.SetSize(W, H);
    Render(bmp.Canvas, Rect(0, 0, W, H));
{$IFDEF FPC}
    bmp.SaveToFile(fn);
{$ELSE}
    if LowerCase(ExtractFileExt(fn)) = '.png' then
    begin
      png := TPngImage.Create;
      try
        png.Assign(bmp);
        png.SaveToFile(fn);
      finally
        png.Free;
      end;
    end
    else
      bmp.SaveToFile(fn);
{$ENDIF}
  finally
    bmp.Free;
  end;
end;

end.