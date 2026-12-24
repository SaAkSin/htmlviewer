{ Draws a page into a PNG file, to look at how the system draws it.
  Usage: PagePicture page.html picture.png [width] }
program PagePicture;

uses
  SysUtils, Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Imaging.pngimage, HtmlGlobals,
  HtmlView;

var
  Form: TForm;
  Viewer: THtmlViewer;
  Bitmap: TBitmap;
  Png: TPngImage;
  Width: Integer;
begin
  Application.Initialize;
  Width := StrToIntDef(ParamStr(3), 800);
  Form := TForm.CreateNew(nil);
  Viewer := THtmlViewer.Create(Form);
  Viewer.Parent := Form;
  Viewer.DefBackground := clWhite;
  Viewer.DefFontColor := clBlack;
  Viewer.LoadFromFile(ThtString(ParamStr(1)));
  Bitmap := Viewer.MakeBitmap(0, Width, Width, Viewer.FullDisplaySize(Width).cy);
  Png := TPngImage.Create;
  try
    Png.Assign(Bitmap);
    Png.SaveToFile(ParamStr(2));
  finally
    Png.Free;
    Bitmap.Free;
    Form.Free;
  end;
end.
