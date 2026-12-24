{ Puts the viewers in the palette of Arti Studio. Programs do not use this unit.

  This file is part of the package of HtmlViewer for Arti Studio, and has the same license.
  See LICENSE.txt. }
unit HtmlViewReg;

interface

procedure Register;

implementation

{$R HtmlView.dcr}
{$R FramView.dcr}
{$R FramBrwz.dcr}

uses
  Classes, HtmlView, FramView, FramBrwz, UrlConn;

procedure Register;
begin
  RegisterComponents('HTML', [THtmlViewer, TFrameViewer, TFrameBrowser, ThtConnectionManager,
    ThtFileConnector, ThtResourceConnector]);
end;

end.
