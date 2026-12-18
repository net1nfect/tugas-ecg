program ECGAnalyzer;
{ Project Lazarus (LCL). Buka file ini di Lazarus:
  Project > Open Project -> ecg.lpi }

{$mode objfpc}{$H+}

uses
  Interfaces, Forms, uMainForm;

{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Title := 'ECG DSP Analyzer';
  Application.Initialize;
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
