program TestMini;

uses
  Vcl.Forms,
  uTestMini in 'uTestMini.pas' {TestMiniForm};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TTestMiniForm, TestMiniForm);
  Application.Run;
end.
