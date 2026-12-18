program ECGAnalyzer;
{ Project Lazarus (LCL). Buka file ini di Lazarus:
  Project > Open Project -> ecg.lpi }

{$mode objfpc}{$H+}
{$IFDEF MSWINDOWS}{$APPTYPE GUI}{$ENDIF}  { Windows: aplikasi GUI, bukan console }

uses
  Interfaces, Forms, uMainForm;

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Title := 'ECG DSP Analyzer';
  Application.Initialize;
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
