unit uMainForm;
{ GUI utama aplikasi analisis sinyal ECG.
  Seluruh kontrol dibuat dari kode (tanpa komponen desain) sehingga satu unit
  yang sama bisa dipakai di Delphi (VCL) dan Lazarus (LCL/gtk). }

{$IFDEF FPC}
  {$MODE OBJFPC}{$H+}
{$ENDIF}

interface

uses
  Classes, SysUtils, Math, Graphics, Controls, Forms, Dialogs, StdCtrls,
  ComCtrls, ExtCtrls
{$IFDEF FPC}
  , LCLType, LCLIntf, Interfaces
{$ELSE}
  , Vcl.Buttons, Winapi.Windows
{$ENDIF}
  , uDSP, uECGData, uPlot;

type
  TPlotView = class
  public
    Box         : TPaintBox;
    Plot        : TPlot;
    StatusLabel : TLabel;
    constructor Create(AParent: TWinControl; const ATitle, AXLab, AYLab: string);
    destructor  Destroy; override;
    procedure PaintBoxPaint(Sender: TObject);
    procedure PaintBoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure Repaint;
  end;

  TMainForm = class(TForm)
  private
    FData       : TECGData;
    FQRS        : TQRSResult;
    FWork       : TDoubleArray;
    { Tab 1 }
    FBox1       : TPlotView;
    { Tab 2 }
    FBox2       : TPlotView;
    { Tab 3 }
    FBox3       : TPlotView;
    { Tab 4 }
    FBox4       : TPlotView;
    FBox4b      : TPlotView;
    { Tab 5 }
    FBox5       : TPlotView;
    FBox5b      : TPlotView;
    FPages      : TPageControl;
    FSideW      : Integer;
    FStatus     : TLabel;
    { hasil-hasil }
    FHR         : Double;
    FSpectrum   : TDoubleArray;
    { kontrol per tab }
    lblFileName : TLabel;
    lblInfo     : TLabel;
    lblFsNote   : TLabel;
    lblReadout1 : TLabel;
    lblReadout2 : TLabel;
    lblReadout3 : TLabel;
    lblReadout4 : TLabel;
    lblReadout5 : TLabel;
    edFs        : TEdit;
    cbChannel   : TComboBox;
    cbTarget    : TComboBox;
    chkAll      : TCheckBox;
    memoSpec    : TMemo;
    edMav       : TEdit;
    lblMavInfo  : TLabel;
    cbFiltKind  : TComboBox;
    cbWindow    : TComboBox;
    edFirM      : TEdit;
    edFc1       : TEdit;
    edFc2       : TEdit;
    chkZero     : TCheckBox;
    memoFilt    : TMemo;
    edPreMav    : TEdit;
    edEnvMav    : TEdit;
    edThrFrac   : TEdit;
    edMinDist   : TEdit;
    lblHR       : TLabel;
    lblRR       : TLabel;
    memoBeats   : TMemo;
  public
    constructor Create(AOwner: TComponent); override;
    destructor  Destroy; override;
    procedure BuildUI;
    function  SelectedSignal: TDoubleArray;
    procedure UpdateDataLabels;
    procedure LoadFile(const fn: string);
    procedure PlotRaw;
    procedure RunPipeline(showErrors: Boolean);
    procedure Log(const s: string);
    function  BeatTemplate(const x: TDoubleArray; fs: Double; peaks: TIntArray;
                           tOffset, dur: Double): TDoubleArray;
    function  ReadFloat(ed: TEdit; def: Double): Double;
    function  ReadInt(ed: TEdit; def: Integer): Integer;
    procedure SavePlotDialog(plot: TPlot; const defName: string);
    function  NewLabel(AParent: TWinControl; AX, AY: Integer;
                       const ACap: string): TLabel;
    function  NewEdit(AParent: TWinControl; AX, AY, AW: Integer;
                      const AVal: string): TEdit;
    function  NewButton(AParent: TWinControl; AX, AY, AW, AH: Integer;
                        const ACap: string; AHandler: TNotifyEvent): TButton;
    function  NewCheck(AParent: TWinControl; AX, AY: Integer;
                       const ACap: string; AChecked: Boolean): TCheckBox;
    function  NewCombo(AParent: TWinControl; AX, AY, AW: Integer): TComboBox;
    function  NewMemo(AParent: TWinControl; AX, AY, AW, AH: Integer): TMemo;
    function  NewPanel(AParent: TWinControl; AAlign: TAlign; ASize: Integer): TPanel;
    procedure ButtonOpenClick(Sender: TObject);
    procedure ButtonApplyFsClick(Sender: TObject);
    procedure ButtonPlotClick(Sender: TObject);
    procedure ButtonDftClick(Sender: TObject);
    procedure ButtonMavClick(Sender: TObject);
    procedure ButtonFiltClick(Sender: TObject);
    procedure ButtonPipelineClick(Sender: TObject);
    procedure ButtonExportClick(Sender: TObject);
    procedure ButtonSave5Click(Sender: TObject);
  end;

var
  MainForm: TMainForm;

implementation

{$IFDEF FPC}
  {$R *.lfm}
{$ELSE}
  {$R *.dfm}
{$ENDIF}

const
  CLR_IN    = TColor($00606060);
  CLR_FILT  = TColor($00C02020);
  CLR_ENV   = TColor($002060C0);
  CLR_MAV   = TColor($00B04000);

{ ===================== TPlotView ===================== }

constructor TPlotView.Create(AParent: TWinControl; const ATitle, AXLab, AYLab: string);
begin
  inherited Create;
  Plot := TPlot.Create;
  Plot.Title := ATitle;
  Plot.XLabel := AXLab;
  Plot.YLabel := AYLab;

  Box := TPaintBox.Create(AParent);
  Box.Parent := AParent;
  Box.Align := alClient;
  Box.OnPaint := {$IFDEF FPC}@{$ENDIF}PaintBoxPaint;
  Box.OnMouseMove := {$IFDEF FPC}@{$ENDIF}PaintBoxMouseMove;
end;

destructor TPlotView.Destroy;
begin
  Plot.Free;
  inherited Destroy;
end;

procedure TPlotView.PaintBoxPaint(Sender: TObject);
begin
  Plot.Render(Box.Canvas, Box.ClientRect);
end;

procedure TPlotView.PaintBoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  if StatusLabel <> nil then
    StatusLabel.Caption := Format('kursor: x = %.4f   y = %.4f',
      [Plot.PixToX(X), Plot.PixToY(Y)]);
end;

procedure TPlotView.Repaint;
begin
  Box.Invalidate;
end;

{ ===================== TMainForm ===================== }

constructor TMainForm.Create(AOwner: TComponent);
var
  i: Integer;
begin
  inherited Create(AOwner);
  FData := TECGData.Create;
  FQRS := nil;
  BuildUI;
  { opsional: file CSV bisa diberikan lewat command line
      ECGAnalyzer data.csv            -> buka file
      ECGAnalyzer data.csv demo       -> hitung DFT, MAV, BPF, lalu tampilkan tab HR
      ECGAnalyzer data.csv tab=2      -> buka file lalu pilih tab ke-2 }
  if (ParamCount > 0) and FileExists(ParamStr(1)) then
    LoadFile(ParamStr(1));
  if ParamCount >= 2 then
  begin
    for i := 2 to ParamCount do
    begin
      if ParamStr(i) = 'demo' then
      begin
        if FData.N > 0 then
        begin
          ButtonDftClick(nil);
          ButtonMavClick(nil);
          ButtonFiltClick(nil);
          RunPipeline(True);
          FPages.ActivePageIndex := 4;
        end;
      end
      else if Copy(ParamStr(i), 1, 4) = 'tab=' then
        FPages.ActivePageIndex := StrToIntDef(Copy(ParamStr(i), 5, 3), 0);
    end;
  end;
end;

destructor TMainForm.Destroy;
begin
  FQRS.Free;
  FData.Free;
  inherited Destroy;
end;

procedure TMainForm.Log(const s: string);
begin
  if FStatus <> nil then FStatus.Caption := s;
end;

function TMainForm.NewLabel(AParent: TWinControl; AX, AY: Integer;
  const ACap: string): TLabel;
begin
  Result := TLabel.Create(AParent);
  Result.Parent := AParent;
  Result.Left := AX;
  Result.Top := AY;
  Result.Caption := ACap;
  Result.AutoSize := True;
end;

function TMainForm.NewEdit(AParent: TWinControl; AX, AY, AW: Integer;
  const AVal: string): TEdit;
begin
  Result := TEdit.Create(AParent);
  Result.Parent := AParent;
  Result.Left := AX;
  Result.Top := AY;
  Result.Width := AW;
  Result.Text := AVal;
end;

function TMainForm.NewButton(AParent: TWinControl; AX, AY, AW, AH: Integer;
  const ACap: string; AHandler: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AParent);
  Result.Parent := AParent;
  Result.Left := AX;
  Result.Top := AY;
  Result.Width := AW;
  Result.Height := AH;
  Result.Caption := ACap;
  Result.OnClick := AHandler;
end;

function TMainForm.NewCheck(AParent: TWinControl; AX, AY: Integer;
  const ACap: string; AChecked: Boolean): TCheckBox;
begin
  Result := TCheckBox.Create(AParent);
  Result.Parent := AParent;
  Result.Left := AX;
  Result.Top := AY;
  Result.Caption := ACap;
  Result.Checked := AChecked;
end;

function TMainForm.NewCombo(AParent: TWinControl; AX, AY, AW: Integer): TComboBox;
begin
  Result := TComboBox.Create(AParent);
  Result.Parent := AParent;
  Result.Left := AX;
  Result.Top := AY;
  Result.Width := AW;
  Result.Style := csDropDownList;
end;

function TMainForm.NewMemo(AParent: TWinControl; AX, AY, AW, AH: Integer): TMemo;
begin
  Result := TMemo.Create(AParent);
  Result.Parent := AParent;
  Result.Left := AX;
  Result.Top := AY;
  Result.Width := AW;
  Result.Height := AH;
  Result.ScrollBars := ssBoth;
  Result.Font.Name := 'Courier New';
  Result.Font.Size := 8;
end;

function TMainForm.NewPanel(AParent: TWinControl; AAlign: TAlign; ASize: Integer): TPanel;
begin
  Result := TPanel.Create(AParent);
  Result.Parent := AParent;
  Result.Align := AAlign;
  Result.BevelOuter := bvNone;
  if (AAlign = alLeft) or (AAlign = alRight) then
    Result.Width := ASize
  else if (AAlign = alTop) or (AAlign = alBottom) then
    Result.Height := ASize;
end;

procedure TMainForm.BuildUI;
var
  tab        : TTabSheet;
  pnl, host  : TPanel;
  host2      : TPanel;
  memo       : TMemo;
begin
  Caption := 'ECG DSP Analyzer - Analisis Sinyal ECG (Delphi / Lazarus)';
  { ukuran mengikuti layar: laptop kecil / VM 1024x768 tetap tampil utuh }
  if (Screen.Width < 1560) or (Screen.Height < 960) then
  begin
    FSideW := 330;
    SetBounds(0, 0, Screen.Width, Screen.Height - 48);
  end
  else
  begin
    FSideW := 440;
    SetBounds(60, 40, 1500, 900);
  end;
  Position := poDesigned;

  FStatus := TLabel.Create(Self);
  FStatus.Parent := Self;
  FStatus.Align := alBottom;
  FStatus.Height := 24;
  FStatus.Font.Style := [fsBold];
  FStatus.Caption := 'Siap. Buka file CSV terlebih dahulu (tab Input CSV).';

  FPages := TPageControl.Create(Self);
  FPages.Parent := Self;
  FPages.Align := alClient;

  { ---------------- Tab 1: Input CSV ---------------- }
  tab := TTabSheet.Create(FPages);
  tab.PageControl := FPages;
  tab.Caption := 'Input CSV';

  pnl := NewPanel(tab, alLeft, FSideW);
  NewButton(pnl, 14, 14, 220, 30, 'Buka File CSV (.csv)', {$IFDEF FPC}@{$ENDIF}ButtonOpenClick);
  lblFileName := NewLabel(pnl, 14, 56, 'File: (belum ada)');
  lblInfo := NewLabel(pnl, 14, 80, 'Jumlah data: -');
  lblFsNote := NewLabel(pnl, 14, 104, '');
  lblFsNote.AutoSize := False;
  lblFsNote.Width := 400;
  lblFsNote.WordWrap := True;
  lblFsNote.Height := 34;
  lblFsNote.Font.Color := TColor($000080C0);

  NewLabel(pnl, 14, 140, 'Frekuensi sampling Fs (Hz):');
  edFs := NewEdit(pnl, 220, 136, 90, '150');
  NewButton(pnl, 318, 134, 60, 26, 'Set', {$IFDEF FPC}@{$ENDIF}ButtonApplyFsClick);

  NewLabel(pnl, 14, 176, 'Kanal sinyal:');
  cbChannel := NewCombo(pnl, 130, 172, 240);
  cbChannel.Items.Add('adc_centered (sinyal ECG)');
  cbChannel.Items.Add('adc_raw (ADC mentah)');
  cbChannel.ItemIndex := 0;

  NewButton(pnl, 14, 212, 220, 30, 'Plot Sinyal', {$IFDEF FPC}@{$ENDIF}ButtonPlotClick);
  lblReadout1 := NewLabel(pnl, 14, 258, 'kursor: -');

  host := NewPanel(tab, alClient, 0);
  FBox1 := TPlotView.Create(host, 'Sinyal ECG (input)', 'waktu (detik)', 'amplitudo (ADC)');
  FBox1.StatusLabel := lblReadout1;

  { ---------------- Tab 2: Analisis Frekuensi ---------------- }
  tab := TTabSheet.Create(FPages);
  tab.PageControl := FPages;
  tab.Caption := 'Analisis Frekuensi';

  pnl := NewPanel(tab, alLeft, FSideW);
  NewLabel(pnl, 14, 14, 'Target DFT:');
  cbTarget := NewCombo(pnl, 14, 36, 330);
  cbTarget.Items.Add('Semua sinyal (All ECG)');
  cbTarget.Items.Add('Gelombang P');
  cbTarget.Items.Add('Kompleks QRS');
  cbTarget.Items.Add('Gelombang T');
  cbTarget.Items.Add('P + QRS + T sekaligus');
  cbTarget.ItemIndex := 0;

  chkAll := NewCheck(pnl, 14, 74, 'Tampilkan P, QRS, T sekaligus', True);
  NewButton(pnl, 14, 104, 240, 30, 'Hitung DFT / Spektrum', {$IFDEF FPC}@{$ENDIF}ButtonDftClick);

  memoSpec := NewMemo(pnl, 14, 146, 360, 330);
  memoSpec.Lines.Add('Hasil akan muncul di sini.');
  lblReadout2 := NewLabel(pnl, 14, 490, 'kursor: -');

  host := NewPanel(tab, alClient, 0);
  FBox2 := TPlotView.Create(host, 'Spektrum Frekuensi (DFT)', 'frekuensi (Hz)', 'magnitudo');
  FBox2.StatusLabel := lblReadout2;

  { ---------------- Tab 3: MAV filter ---------------- }
  tab := TTabSheet.Create(FPages);
  tab.PageControl := FPages;
  tab.Caption := 'MAV filter';

  pnl := NewPanel(tab, alLeft, FSideW);
  NewLabel(pnl, 14, 14, 'Panjang jendela MAV (M, sampel):');
  edMav := NewEdit(pnl, 260, 10, 90, '5');
  NewButton(pnl, 14, 50, 220, 30, 'Proses MAV', {$IFDEF FPC}@{$ENDIF}ButtonMavClick);
  lblMavInfo := NewLabel(pnl, 14, 90, 'MAV belum dihitung.');
  lblReadout3 := NewLabel(pnl, 14, 120, 'kursor: -');

  host := NewPanel(tab, alClient, 0);
  FBox3 := TPlotView.Create(host, 'Sinyal asli vs Moving Average (MAV)', 'waktu (detik)', 'amplitudo');
  FBox3.StatusLabel := lblReadout3;

  { ---------------- Tab 4: Filter BPF ---------------- }
  tab := TTabSheet.Create(FPages);
  tab.PageControl := FPages;
  tab.Caption := 'Filter BPF';

  pnl := NewPanel(tab, alLeft, FSideW);
  NewLabel(pnl, 14, 14, 'Jenis filter:');
  cbFiltKind := NewCombo(pnl, 150, 10, 220);
  cbFiltKind.Items.Add(FilterKindNames[ftLPF]);
  cbFiltKind.Items.Add(FilterKindNames[ftHPF]);
  cbFiltKind.Items.Add(FilterKindNames[ftBPF]);
  cbFiltKind.Items.Add(FilterKindNames[ftBSF]);
  cbFiltKind.ItemIndex := 2;

  NewLabel(pnl, 14, 46, 'Window:');
  cbWindow := NewCombo(pnl, 150, 42, 220);
  cbWindow.Items.Add(WindowKindNames[wkRect]);
  cbWindow.Items.Add(WindowKindNames[wkBartlett]);
  cbWindow.Items.Add(WindowKindNames[wkHann]);
  cbWindow.Items.Add(WindowKindNames[wkHamming]);
  cbWindow.Items.Add(WindowKindNames[wkBlackman]);
  cbWindow.ItemIndex := 3;

  NewLabel(pnl, 14, 78, 'Orde (M - setengah jumlah tap):');
  edFirM := NewEdit(pnl, 300, 74, 70, '20');

  NewLabel(pnl, 14, 110, 'fc1 / FL (Hz):');
  edFc1 := NewEdit(pnl, 150, 106, 70, '5');

  NewLabel(pnl, 14, 142, 'fc2 / FH (Hz):');
  edFc2 := NewEdit(pnl, 150, 138, 70, '15');

  chkZero := NewCheck(pnl, 14, 172, 'Filter fase nol (maju-mundur)', True);
  NewButton(pnl, 14, 200, 220, 30, 'Proses Filter', {$IFDEF FPC}@{$ENDIF}ButtonFiltClick);

  memoFilt := NewMemo(pnl, 14, 242, 360, 220);
  memoFilt.Lines.Add('Koefisien h[n] akan ditampilkan di sini.');
  lblReadout4 := NewLabel(pnl, 14, 474, 'kursor: -');

  host := NewPanel(tab, alClient, 0);
  host2 := NewPanel(host, alTop, 320);
  FBox4 := TPlotView.Create(host2, 'Sinyal hasil filter', 'waktu (detik)', 'amplitudo');
  FBox4.StatusLabel := lblReadout4;
  FBox4b := TPlotView.Create(host, 'Impulse response h[n]', 'n (sampel)', 'h[n]');

  { ---------------- Tab 5: Deteksi QRS & HR ---------------- }
  tab := TTabSheet.Create(FPages);
  tab.PageControl := FPages;
  tab.Caption := 'Deteksi QRS + HR';

  pnl := NewPanel(tab, alLeft, FSideW);
  NewLabel(pnl, 14, 14, 'MAV pra-filter (sampel):');
  edPreMav := NewEdit(pnl, 260, 10, 90, '3');
  NewLabel(pnl, 14, 46, 'MAV envelope (sampel):');
  edEnvMav := NewEdit(pnl, 260, 42, 90, '10');
  NewLabel(pnl, 14, 78, 'Fraksi threshold (0..1):');
  edThrFrac := NewEdit(pnl, 260, 74, 90, '0.15');
  NewLabel(pnl, 14, 110, 'Jarak minimum peak (detik):');
  edMinDist := NewEdit(pnl, 260, 106, 90, '0.40');

  NewLabel(pnl, 14, 142, 'BPF memakai fc1/fc2/M/window dari tab "Filter BPF".');
  NewButton(pnl, 14, 168, 260, 32, 'PROSES PIPELINE DETEKSI QRS', {$IFDEF FPC}@{$ENDIF}ButtonPipelineClick);

  lblHR := NewLabel(pnl, 14, 214, 'Heart Rate: -');
  lblHR.Font.Style := [fsBold];
  lblHR.Font.Size := 14;

  lblRR := NewLabel(pnl, 14, 250, 'RR: -');
  lblRR.Font.Style := [fsBold];

  NewButton(pnl, 14, 286, 180, 30, 'Export hasil ke CSV', {$IFDEF FPC}@{$ENDIF}ButtonExportClick);
  NewButton(pnl, 204, 286, 170, 30, 'Simpan grafik (PNG)', {$IFDEF FPC}@{$ENDIF}ButtonSave5Click);

  memoBeats := NewMemo(pnl, 14, 326, 360, 240);
  memoBeats.Lines.Add('Daftar RR interval & HR per beat akan muncul di sini.');
  lblReadout5 := NewLabel(pnl, 14, 578, 'kursor: -');

  host := NewPanel(tab, alClient, 0);
  host2 := NewPanel(host, alTop, 380);
  FBox5 := TPlotView.Create(host2, 'ECG mentah vs BPF (QRS) + puncak R', 'waktu (detik)', 'amp');
  FBox5.StatusLabel := lblReadout5;
  FBox5b := TPlotView.Create(host, 'Envelope (hasil squaring + MAV) + threshold',
    'waktu (detik)', 'energi');

  { ---------------- Tab 6: Petunjuk ---------------- }
  tab := TTabSheet.Create(FPages);
  tab.PageControl := FPages;
  tab.Caption := 'Petunjuk';
  memo := NewMemo(tab, 0, 0, 900, 600);
  memo.Align := alClient;
  memo.Font.Name := 'Segoe UI';
  memo.Font.Size := 10;
  memo.Lines.Add('ALUR PENGOLAHAN (sesuai slide kuliah)');
  memo.Lines.Add('');
  memo.Lines.Add('  Raw ECG -> DFT -> MAV (pre-filter) -> BPF (fc1, fc2)');
  memo.Lines.Add('           -> Squaring -> MAV -> Threshold -> deteksi QRS -> HR');
  memo.Lines.Add('           HR (bpm) = 60 / interval RR (detik)');
  memo.Lines.Add('');
  memo.Lines.Add('LANGKAH PAKAI');
  memo.Lines.Add('  1. Tab "Input CSV": pilih file CSV alat ECG, isi Fs bila perlu, klik Plot.');
  memo.Lines.Add('  2. Tab "Analisis Frekuensi": hitung spektrum All ECG / P / QRS / T.');
  memo.Lines.Add('  3. Tab "MAV filter": bandingkan sinyal asli dengan MAV.');
  memo.Lines.Add('  4. Tab "Filter BPF": pilih window, orde, fc1, fc2, lalu proses.');
  memo.Lines.Add('  5. Tab "Deteksi QRS & HR": jalankan pipeline, baca HR dan RR interval.');
  memo.Lines.Add('');
  memo.Lines.Add('FORMAT CSV: kolom dipisah ";" atau ","; kolom 1 waktu, kolom 2 ADC mentah,');
  memo.Lines.Add('kolom 3 sinyal ECG terpusat (adc_centered). Kalau kolom waktu tidak konsisten,');
  memo.Lines.Add('Fs diambil dari isian manual (default 150 Hz).');

  FPages.ActivePageIndex := 0;
end;

function TMainForm.ReadFloat(ed: TEdit; def: Double): Double;
begin
  Result := StrToFloatDef(Trim(ed.Text), def);
end;

function TMainForm.ReadInt(ed: TEdit; def: Integer): Integer;
begin
  Result := StrToIntDef(Trim(ed.Text), def);
end;

function TMainForm.SelectedSignal: TDoubleArray;
begin
  if (cbChannel <> nil) and (cbChannel.ItemIndex = 1) then
    Result := VecCopy(FData.Raw)
  else
    Result := VecCopy(FData.Signal);
end;

procedure TMainForm.UpdateDataLabels;
begin
  lblFileName.Caption := 'File: ' + ExtractFileName(FData.FileName);
  lblInfo.Caption := Format('N = %d sampel  |  %.2f s  |  Fs = %.2f Hz',
    [FData.N, FData.Duration, FData.Fs]);
  if FData.TimeJumps > 0 then
    lblFsNote.Caption := Format('Catatan: kolom waktu tidak konsisten (%d lompatan). ' +
      'Estimasi dari kolom waktu = %.2f Hz, jadi Fs diisi manual.', [FData.TimeJumps, FData.FsFromTime])
  else if FData.FsFromTime > 0 then
    lblFsNote.Caption := Format('Est. dari kolom waktu: %.2f Hz', [FData.FsFromTime])
  else
    lblFsNote.Caption := '';
end;

procedure TMainForm.LoadFile(const fn: string);
begin
  if not FileExists(fn) then Exit;
  FData.LoadCSV(fn);
  if FData.N = 0 then
  begin
    ShowMessage('File CSV tidak berisi data yang bisa dibaca.');
    Exit;
  end;
  edFs.Text := FormatFloat('0.###', FData.Fs);
  UpdateDataLabels;
  FreeAndNil(FQRS);
  RunPipeline(False);
  PlotRaw;
  Log(Format('Dimuat %d sampel dari %s. Fs = %.2f Hz.', [FData.N,
    ExtractFileName(FData.FileName), FData.Fs]));
end;

procedure TMainForm.PlotRaw;
var
  i: Integer;
  tt: TDoubleArray;
begin
  if FData.N = 0 then Exit;
  FWork := SelectedSignal;
  tt := VecAlloc(FData.N);
  for i := 0 to FData.N - 1 do tt[i] := FData.TimeAt(i);

  FBox1.Plot.Clear;
  FBox1.Plot.AddSeries('ECG', CLR_FILT);
  FBox1.Plot.Series[0].X := tt;
  FBox1.Plot.Series[0].Y := FWork;
  FBox1.Plot.ClearMarkers;
  if (FQRS <> nil) then
    for i := 0 to High(FQRS.Peaks) do
      FBox1.Plot.AddMarker(FData.TimeAt(FQRS.Peaks[i]));
  FBox1.Repaint;
end;

function TMainForm.BeatTemplate(const x: TDoubleArray; fs: Double; peaks: TIntArray;
  tOffset, dur: Double): TDoubleArray;
var
  i, j, cnt, start, nseg: Integer;
begin
  cnt := Round(dur * fs);
  if cnt < 8 then cnt := 8;
  Result := VecAlloc(cnt);
  if (Length(x) = 0) or (Length(peaks) = 0) or (fs <= 0) then Exit;
  nseg := 0;
  for i := 0 to High(peaks) do
  begin
    start := peaks[i] + Round(tOffset * fs);
    if (start < 0) or (start + cnt - 1 > High(x)) then Continue;
    for j := 0 to cnt - 1 do
      Result[j] := Result[j] + x[start + j];
    Inc(nseg);
  end;
  if nseg > 0 then
    for j := 0 to cnt - 1 do
      Result[j] := Result[j] / nseg;
end;

procedure TMainForm.ButtonOpenClick(Sender: TObject);
var
  dlg: TOpenDialog;
begin
  dlg := TOpenDialog.Create(nil);
  try
    dlg.Filter := 'File CSV (*.csv)|*.csv|Semua file (*.*)|*.*';
    dlg.Title := 'Pilih file data ECG (CSV)';
    if not dlg.Execute then Exit;
    LoadFile(dlg.FileName);
  finally
    dlg.Free;
  end;
end;

procedure TMainForm.ButtonApplyFsClick(Sender: TObject);
var
  v: Double;
begin
  v := ReadFloat(edFs, FData.Fs);
  if v <= 0 then
  begin
    ShowMessage('Fs harus lebih besar dari 0.');
    Exit;
  end;
  FData.Fs := v;
  FreeAndNil(FQRS);
  UpdateDataLabels;
  PlotRaw;
  RunPipeline(False);
  Log(Format('Fs diubah menjadi %.2f Hz.', [v]));
end;

procedure TMainForm.ButtonPlotClick(Sender: TObject);
begin
  if FData.N = 0 then
  begin
    ShowMessage('Belum ada data. Buka file CSV dulu.');
    Exit;
  end;
  PlotRaw;
  Log('Sinyal digambar.');
end;

procedure TMainForm.ButtonDftClick(Sender: TObject);
var
  x, tplP, tplQ, tplT: TDoubleArray;
  f1, m1, f2, m2, f3, m3, f4, m4: TDoubleArray;
  fs: Double;
  sl: TStrings;
  PSx: TPlotSeries;
  fAll, fP, fQ, fT: Double;
begin
  if FData.N = 0 then
  begin
    ShowMessage('Belum ada data. Buka file CSV dulu.');
    Exit;
  end;
  fs := FData.Fs;
  x := SelectedSignal;
  if FQRS = nil then RunPipeline(False);

  { template gelombang P, QRS, T dirata-ratakan dari semua beat }
  if (FQRS <> nil) and (Length(FQRS.Peaks) > 1) then
  begin
    tplP := BeatTemplate(x, fs, FQRS.Peaks, -0.30, 0.25);
    tplQ := BeatTemplate(x, fs, FQRS.Peaks, -0.08, 0.16);
    tplT := BeatTemplate(x, fs, FQRS.Peaks,  0.12, 0.36);
  end
  else
  begin
    tplP := VecCopy(x);
    tplQ := VecCopy(x);
    tplT := VecCopy(x);
  end;

  FFTMagnitude(x,    fs, f1, m1);
  FFTMagnitude(tplP, fs, f2, m2);
  FFTMagnitude(tplQ, fs, f3, m3);
  FFTMagnitude(tplT, fs, f4, m4);

  fAll := DominantFreq(x,    fs, 0.5, Min(40, fs / 2));
  fP   := DominantFreq(tplP, fs, 0.5, Min(40, fs / 2));
  fQ   := DominantFreq(tplQ, fs, 0.5, Min(40, fs / 2));
  fT   := DominantFreq(tplT, fs, 0.5, Min(40, fs / 2));

  FBox2.Plot.Clear;
  if chkAll.Checked then
  begin
    begin
      PSx := FBox2.Plot.AddSeries('All ECG', clMaroon);
      PSx.X := f1; PSx.Y := m1;
    end;
    begin
      PSx := FBox2.Plot.AddSeries('P', clBlue);
      PSx.X := f2; PSx.Y := m2;
    end;
    begin
      PSx := FBox2.Plot.AddSeries('QRS', clRed);
      PSx.X := f3; PSx.Y := m3;
    end;
    begin
      PSx := FBox2.Plot.AddSeries('T', clGreen);
      PSx.X := f4; PSx.Y := m4;
    end;
  end
  else
    case cbTarget.ItemIndex of
      0: begin
      PSx := FBox2.Plot.AddSeries('All ECG', clMaroon);
      PSx.X := f1; PSx.Y := m1;
    end;
      1: begin
      PSx := FBox2.Plot.AddSeries('Gelombang P', clBlue);
      PSx.X := f2; PSx.Y := m2;
    end;
      2: begin
      PSx := FBox2.Plot.AddSeries('Kompleks QRS', clRed);
      PSx.X := f3; PSx.Y := m3;
    end;
      3: begin
      PSx := FBox2.Plot.AddSeries('Gelombang T', clGreen);
      PSx.X := f4; PSx.Y := m4;
    end;
      4: begin
           begin
      PSx := FBox2.Plot.AddSeries('All ECG', clMaroon);
      PSx.X := f1; PSx.Y := m1;
    end;
           begin
      PSx := FBox2.Plot.AddSeries('P', clBlue);
      PSx.X := f2; PSx.Y := m2;
    end;
           begin
      PSx := FBox2.Plot.AddSeries('QRS', clRed);
      PSx.X := f3; PSx.Y := m3;
    end;
           begin
      PSx := FBox2.Plot.AddSeries('T', clGreen);
      PSx.X := f4; PSx.Y := m4;
    end;
         end;
    end;
  FBox2.Plot.SetYRange(0, VecMax(m3) * 1.05);
  FBox2.Repaint;

  sl := memoSpec.Lines;
  sl.BeginUpdate;
  sl.Clear;
  sl.Add('Analisis spektrum (DFT/FFT), Fs = ' + FormatFloat('0.##', fs) + ' Hz');
  sl.Add('Jumlah sampel = ' + IntToStr(FData.N));
  sl.Add('');
  sl.Add('Frekuensi dominan (0.5 - 40 Hz):');
  sl.Add('  All ECG   : ' + FormatFloat('0.00', fAll) + ' Hz');
  sl.Add('  Gelombang P: ' + FormatFloat('0.00', fP) + ' Hz');
  sl.Add('  Kompleks QRS: ' + FormatFloat('0.00', fQ) + ' Hz');
  sl.Add('  Gelombang T: ' + FormatFloat('0.00', fT) + ' Hz');
  sl.Add('');
  sl.Add('Resolusi frekuensi: ' + FormatFloat('0.000', fs / 256) + ' Hz (FFT 256 titik)');
  sl.Add('Template P/QRS/T = rata-rata semua beat hasil deteksi pipeline.');

  sl.EndUpdate;
  Log('DFT selesai.');
end;

procedure TMainForm.ButtonMavClick(Sender: TObject);
var
  x, y: TDoubleArray;
  m, i: Integer;
  tt: TDoubleArray;
  PS0, PS1: TPlotSeries;
begin
  if FData.N = 0 then
  begin
    ShowMessage('Belum ada data. Buka file CSV dulu.');
    Exit;
  end;
  m := ReadInt(edMav, 5);
  if m < 1 then m := 1;
  x := SelectedSignal;
  y := MovingAverage(x, m);

  tt := VecAlloc(FData.N);
  for i := 0 to FData.N - 1 do tt[i] := FData.TimeAt(i);

  FBox3.Plot.Clear;
  PS0 := FBox3.Plot.AddSeries('Input', CLR_IN);
  PS0.X := tt; PS0.Y := x;
  PS1 := FBox3.Plot.AddSeries('MAV', CLR_MAV);
  PS1.X := tt; PS1.Y := y;
  FBox3.Repaint;
  lblMavInfo.Caption := Format('MAV M = %d sampel (%.1f ms). Puncak input = %.2f, puncak MAV = %.2f',
    [m, m / FData.Fs * 1000, VecMax(x), VecMax(y)]);
  Log('MAV selesai.');
end;

procedure TMainForm.ButtonFiltClick(Sender: TObject);
var
  x, y, h: TDoubleArray;
  m, kind, i, taps: Integer;
  fc1, fc2, fs: Double;
  tt, hn: TDoubleArray;
  PSx: TPlotSeries;
  sl: TStrings;
begin
  if FData.N = 0 then
  begin
    ShowMessage('Belum ada data. Buka file CSV dulu.');
    Exit;
  end;
  fs := FData.Fs;
  m := ReadInt(edFirM, 20);
  if m < 1 then m := 1;
  if m > 400 then m := 400;
  fc1 := ReadFloat(edFc1, 5);
  fc2 := ReadFloat(edFc2, 15);
  if fc2 > fs / 2 * 0.95 then fc2 := fs / 2 * 0.95;
  if fc1 >= fc2 then fc1 := fc2 / 2;
  if fc1 < 0 then fc1 := 0;
  kind := cbFiltKind.ItemIndex;

  h := DesignFIR(TFilterKind(kind), fc1, fc2, fs, m, TWindowKind(cbWindow.ItemIndex));
  taps := Length(h);

  x := SelectedSignal;
  if chkZero.Checked then
    y := FiltFilt(x, h)
  else
    y := ConvolveSame(x, h);

  tt := VecAlloc(FData.N);
  for i := 0 to FData.N - 1 do tt[i] := FData.TimeAt(i);

  FBox4.Plot.Clear;
  begin
      PSx := FBox4.Plot.AddSeries('Input', CLR_IN);
      PSx.X := tt; PSx.Y := x;
    end;
  begin
      PSx := FBox4.Plot.AddSeries('Output', CLR_FILT);
      PSx.X := tt; PSx.Y := y;
    end;
  FBox4.Repaint;

  SetLength(hn, taps);
  for i := 0 to taps - 1 do
    hn[i] := h[i];
  FBox4b.Plot.Clear;
  { sumbu x h[n] 0..taps-1 }
  tt := VecAlloc(taps);
  for i := 0 to taps - 1 do tt[i] := i;
  PSx := FBox4b.Plot.AddSeries('h[n]', clPurple, 1, psStem);
  PSx.X := tt; PSx.Y := hn;
  FBox4b.Repaint;

  sl := memoFilt.Lines;
  sl.BeginUpdate;
  sl.Clear;
  sl.Add(Format('Filter: %s   Window: %s', [FilterKindNames[TFilterKind(kind)],
    WindowKindNames[TWindowKind(cbWindow.ItemIndex)]]));
  sl.Add(Format('M = %d  ->  jumlah tap = %d', [m, taps]));
  sl.Add(Format('fc1 = %.2f Hz   fc2 = %.2f Hz   Fs = %.2f Hz', [fc1, fc2, fs]));
  if chkZero.Checked then
    sl.Add('Mode: fase nol (filtfilt / forward-backward)')
  else
    sl.Add('Mode: konvolusi biasa (fase tidak nol)');
  sl.Add('');
  sl.Add('Koefisien h[0..9]:');
  for i := 0 to Min(9, taps - 1) do
    sl.Add(Format('  h[%d] = %.6f', [i, h[i]]));
  sl.EndUpdate;
  Log(Format('Filter %s selesai (%d tap).', [FilterKindNames[TFilterKind(kind)], taps]));
end;

procedure TMainForm.RunPipeline(showErrors: Boolean);
var
  cfg: TQRSConfig;
  x: TDoubleArray;
  i: Integer;
  tt, thrLine: TDoubleArray;
  PSx: TPlotSeries;
  sl: TStrings;
begin
  if FData.N < 16 then Exit;
  x := SelectedSignal;

  cfg := DefaultQRSConfig(FData.Fs);
  cfg.PreMav        := ReadInt(edPreMav, 3);
  cfg.FirM          := ReadInt(edFirM, 20);
  cfg.Window        := TWindowKind(cbWindow.ItemIndex);
  cfg.Fc1           := ReadFloat(edFc1, 5);
  cfg.Fc2           := ReadFloat(edFc2, 15);
  cfg.EnvMav        := ReadInt(edEnvMav, 10);
  cfg.ThresholdFrac := ReadFloat(edThrFrac, 0.15);
  cfg.MinDistSec    := ReadFloat(edMinDist, 0.40);

  if cfg.Fc2 > FData.Fs / 2 * 0.95 then cfg.Fc2 := FData.Fs / 2 * 0.95;
  if cfg.Fc1 >= cfg.Fc2 then cfg.Fc1 := cfg.Fc2 / 2;
  if cfg.FirM > 400 then cfg.FirM := 400;
  if cfg.FirM < 1 then cfg.FirM := 1;

  FreeAndNil(FQRS);
  FQRS := DetectHeartRate(x, FData.Fs, cfg);
  FHR := FQRS.HR;

  tt := VecAlloc(FData.N);
  for i := 0 to FData.N - 1 do tt[i] := FData.TimeAt(i);

  FBox5.Plot.Clear;
  PSx := FBox5.Plot.AddSeries('ECG mentah', clGray);
  PSx.X := tt; PSx.Y := x;
  PSx := FBox5.Plot.AddSeries('BPF (kompleks QRS)', CLR_FILT);
  PSx.X := tt; PSx.Y := FQRS.Filtered;
  FBox5.Plot.ClearMarkers;
  for i := 0 to High(FQRS.Peaks) do
    FBox5.Plot.AddMarker(FData.TimeAt(FQRS.Peaks[i]));
  FBox5.Repaint;

  FBox5b.Plot.Clear;
  PSx := FBox5b.Plot.AddSeries('Envelope', CLR_ENV);
  PSx.X := tt; PSx.Y := FQRS.Envelope;
  SetLength(thrLine, 2);
  tt := VecAlloc(2);
  tt[0] := 0; tt[1] := FData.Duration;
  thrLine[0] := FQRS.Threshold; thrLine[1] := FQRS.Threshold;
  PSx := FBox5b.Plot.AddSeries('Threshold', clRed);
  PSx.X := tt; PSx.Y := thrLine;
  FBox5b.Repaint;

  lblHR.Caption := Format('Heart Rate: %.1f bpm', [FQRS.HR]);
  if Length(FQRS.RR) > 0 then
    lblRR.Caption := Format('RR median %.0f ms | mean %.0f ms | SDNN %.0f ms | %d beat',
      [FQRS.BestRR * 1000, VecMean(FQRS.RR) * 1000, FQRS.SDNN, Length(FQRS.Peaks)])
  else
    lblRR.Caption := 'RR: tidak ada beat terdeteksi (turunkan threshold).';

  sl := memoBeats.Lines;
  sl.BeginUpdate;
  sl.Clear;
  sl.Add(Format('HR = 60 / RR.  Fs = %.2f Hz  BPF %.1f-%.1f Hz  M = %d',
    [FData.Fs, cfg.Fc1, cfg.Fc2, cfg.FirM]));
  sl.Add('beat  idx   t(s)     RR(s)   HR(bpm)');
  for i := 0 to High(FQRS.RR) do
    sl.Add(Format('%4d %5d %8.3f %7.3f %8.1f',
      [i + 1, FQRS.Peaks[i], FQRS.Peaks[i] / FData.Fs, FQRS.RR[i], FQRS.HRInst[i]]));
  sl.EndUpdate;

  PlotRaw;
  if showErrors then
    Log(Format('Pipeline selesai: %d beat, HR = %.1f bpm.', [Length(FQRS.Peaks), FQRS.HR]))
  else
    Log('Pipeline dijalankan otomatis setelah data dimuat.');
end;

procedure TMainForm.ButtonPipelineClick(Sender: TObject);
begin
  if FData.N = 0 then
  begin
    ShowMessage('Belum ada data. Buka file CSV dulu.');
    Exit;
  end;
  RunPipeline(True);
end;

procedure TMainForm.ButtonExportClick(Sender: TObject);
var
  dlg: TSaveDialog;
  sl: TStringList;
begin
  if FQRS = nil then
  begin
    ShowMessage('Jalankan pipeline dulu.');
    Exit;
  end;
  dlg := TSaveDialog.Create(nil);
  try
    dlg.Filter := 'File CSV (*.csv)|*.csv';
    dlg.FileName := 'hasil_hr.csv';
    if not dlg.Execute then Exit;
    sl := TStringList.Create;
    try
      sl.Text := ResultToCSV(FData, FQRS);
      sl.SaveToFile(dlg.FileName);
    finally
      sl.Free;
    end;
    Log('Hasil HR disimpan ke ' + dlg.FileName);
  finally
    dlg.Free;
  end;
end;

procedure TMainForm.SavePlotDialog(plot: TPlot; const defName: string);
var
  dlg: TSaveDialog;
begin
  dlg := TSaveDialog.Create(nil);
  try
    dlg.Filter := 'PNG (*.png)|*.png|Bitmap (*.bmp)|*.bmp';
    dlg.FileName := defName;
    if not dlg.Execute then Exit;
    plot.SaveToFile(dlg.FileName, 1400, 500);
    Log('Grafik disimpan ke ' + dlg.FileName);
  finally
    dlg.Free;
  end;
end;

procedure TMainForm.ButtonSave5Click(Sender: TObject);
begin
  SavePlotDialog(FBox5.Plot, 'grafik_qrs.png');
end;

end.
