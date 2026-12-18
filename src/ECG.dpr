program ECGAnalyzer;
{ Project Delphi (VCL). Buka file ini di Delphi (File > Open Project).
  Semua kontrol dibuat dari kode di uMainForm, jadi desain form cukup kosong. }

uses
  Vcl.Forms,
  uMainForm in 'uMainForm.pas' {MainForm},
  uPlot in 'uPlot.pas',
  uDSP in 'uDSP.pas',
  uECGData in 'uECGData.pas';

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
