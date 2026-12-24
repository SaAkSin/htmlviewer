{ Loads pages into the viewers without a screen, and uses them as a person would. }
program HtmlTests;

{$APPTYPE CONSOLE}

uses
  SysUtils, Classes, Types, System.UITypes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.Backend, Vcl.Backend.Headless, HtmlGlobals, HtmlBuffer, HtmlUn2, HtmlPrinter, HtmlSubs, HtmlView,
  FramView, FramBrwz, StyleTypes, UrlSubs;

type
  TOpenControl = class(TWinControl);
  TOpenViewer = class(THtmlViewer);

  TEvents = class
    Clicked, Covered, Action, Method, Target, Query: ThtString;
    Results: string;
    Stop: Boolean;
    Footers: Integer;
    { The browser does not free what it is given. }
    Page: TStringStream;
    procedure HotSpotClick(Sender: TObject; const SRC: ThtString; var Handled: Boolean);
    procedure HotSpotCovered(Sender: TObject; const SRC: ThtString);
    procedure Submit(Sender: TObject; const AAction, ATarget, EncType, AMethod: ThtString;
      AResults: ThtStringList);
    procedure Footer(Sender: TObject; Canvas: TCanvas; NumPage, W, H: Integer;
      var StopPrinting: Boolean);
    procedure Request(Sender: TObject; IsGet: Boolean; const URL, AQuery: ThtString;
      Reload: Boolean; var NewURL: ThtString; var DocType: ThtmlFileType; var Stream: TStream);
  end;

var
  Checks, Failed: Integer;
  Folder: string;
  Events: TEvents;
  Form: TForm;
  Viewer: THtmlViewer;

procedure Check(Good: Boolean; const Name: string);
begin
  Inc(Checks);
  if Good then Exit;
  Inc(Failed);
  WriteLn('FAILED ', Name);
end;

procedure CheckText(const Got, Wanted, Name: string);
begin
  Check(Got = Wanted, Name + ': got "' + Got + '", wanted "' + Wanted + '"');
end;

procedure CheckNumber(Got, Wanted: Integer; const Name: string);
begin
  CheckText(IntToStr(Got), IntToStr(Wanted), Name);
end;

{ TEvents }

procedure TEvents.HotSpotClick(Sender: TObject; const SRC: ThtString; var Handled: Boolean);
begin
  Clicked := SRC;
  Handled := Stop;
end;

procedure TEvents.HotSpotCovered(Sender: TObject; const SRC: ThtString);
begin
  Covered := SRC;
end;

procedure TEvents.Submit(Sender: TObject; const AAction, ATarget, EncType, AMethod: ThtString;
  AResults: ThtStringList);
var
  I: Integer;
begin
  Action := AAction;
  Target := ATarget;
  Method := AMethod;
  Results := '';
  for I := 0 to AResults.Count - 1 do
    Results := Results + UTF8Encode(AResults[I]) + ';';
  AResults.Free;
end;

procedure TEvents.Footer(Sender: TObject; Canvas: TCanvas; NumPage, W, H: Integer;
  var StopPrinting: Boolean);
begin
  Inc(Footers);
  Canvas.TextOut(10, 10, 'page ' + IntToStr(NumPage));
end;

procedure TEvents.Request(Sender: TObject; IsGet: Boolean; const URL, AQuery: ThtString;
  Reload: Boolean; var NewURL: ThtString; var DocType: ThtmlFileType; var Stream: TStream);
begin
  Query := Query + URL + '?' + AQuery + ' ';
  Page.Free;
  Page := TStringStream.Create('<html><title>T</title><body>' + UTF8Encode(URL) +
    '<a href="next.html">next</a><form action="find.cgi" method="get">' +
    '<input name="q" value="a b"><input type="submit" name="go" value="Go"></form></body></html>');
  Stream := Page;
  DocType := HTMLType;
end;

{ Tools }

procedure Settle;
var
  I: Integer;
begin
  for I := 1 to 5 do
    Backend.ProcessMessages;
end;

{ The control that shows the page }
function PagePanel(AViewer: THtmlViewer): TWinControl;
begin
  Result := AViewer.SectionList.PPanel;
end;

function WidgetOf(Control: TWinControl): THeadlessWidget;
begin
  Result := TOpenControl(Control).Widget as THeadlessWidget;
end;

function Drawn(Control: TWinControl): string;
var
  Context: TRecordingContext;
begin
  Context := TRecordingContext.Create;
  try
    WidgetOf(Control).Host.Paint(Context);
    Result := Context.Log.Text;
  finally
    Context.Free;
  end;
end;

function Occurs(const Part, Text: string): Integer;
var
  At: Integer;
begin
  Result := 0;
  At := Pos(Part, Text);
  while At > 0 do
  begin
    Inc(Result);
    At := Pos(Part, Text, At + Length(Part));
  end;
end;

{ A point of the first link to Url in sight, in the panel with the page }
function FindLink(AViewer: THtmlViewer; const Url: ThtString; out Point: TPoint): Boolean;
var
  X, Y: Integer;
  Target: TUrlTarget;
  Control: TIDObject;
  Title: ThtString;
begin
  { The places of the lines are known when they are drawn. }
  Drawn(PagePanel(AViewer));
  Result := False;
  Y := 0;
  while Y < AViewer.Height do
  begin
    X := 0;
    while X < AViewer.Width do
    begin
      Target := nil;
      if (guUrl in AViewer.GetURL(X, Y, Target, Control, Title)) and (Target <> nil) then
        Result := Target.Url = Url;
      Target.Free;
      if Result then
      begin
        Point := Types.Point(X + 1, Y + 1);
        Exit;
      end;
      Inc(X, 3);
    end;
    Inc(Y, 3);
  end;
end;

procedure ClickAt(Control: TWinControl; const P: TPoint);
var
  Host: TWidgetHost;
begin
  Host := WidgetOf(Control).Host;
  Host.MouseMove([], P.X, P.Y);
  Host.MouseDown(mbLeft, [ssLeft], P.X, P.Y);
  Host.MouseUp(mbLeft, [], P.X, P.Y);
  Settle;
end;

procedure ClickLink(AViewer: THtmlViewer; const Url: ThtString);
var
  P: TPoint;
begin
  if FindLink(AViewer, Url, P) then
    ClickAt(PagePanel(AViewer), P)
  else
    Check(False, 'link ' + UTF8Encode(Url) + ' in ' + Drawn(PagePanel(AViewer)));
end;

function FormControl(const Name: ThtString): TFormControlObj;
var
  I: Integer;
begin
  for I := 0 to Viewer.FormControlList.Count - 1 do
  begin
    Result := Viewer.FormControlList[I];
    if Result.Name = Name then Exit;
  end;
  Result := nil;
end;

{ Tests }

procedure TestPage;
var
  Log: string;
begin
  Viewer.LoadFromFile(Folder + 'features.html');
  Settle;
  CheckText(UTF8Encode(Viewer.DocumentTitle), '한글 제목', 'title');
  Log := Drawn(PagePanel(Viewer));
  Check(Pos('안녕하세요 HtmlViewer', Log) > 0, 'heading');
  Check(Pos('"A."', Log) > 0, 'numbers of a list');
  Check(Pos('€', Log) > 0, 'entity');
  Check(Pos('–', Log) > 0, 'number of windows-1252');
  Check(Pos('없는 그림', Log) > 0, 'text of a missing picture');
  CheckNumber(Occurs('bitmap ', Log), 4, 'pictures');
  Check(Pos('path ', Log) > 0, 'broken borders');
  Check(TOpenViewer(Viewer).VScrollBar.Visible, 'scroll bar');
end;

procedure TestScrolling;
var
  Panel: THeadlessWidget;
  Key: Word;
begin
  Panel := WidgetOf(PagePanel(Viewer));
  CheckNumber(Viewer.VScrollBarPosition, 0, 'start');
  Check(Panel.Host.MouseWheel([], -120, 5, 5), 'the wheel is used');
  CheckNumber(Viewer.VScrollBarPosition, 60, 'wheel');
  Key := vkEnd;
  WidgetOf(Viewer).Host.KeyDown(Key, [ssCtrl]);
  Check(Viewer.VScrollBarPosition > 150, 'end');
  Check(Pos('keeps spaces', Drawn(PagePanel(Viewer))) > 0, 'end is drawn');
  Key := vkHome;
  WidgetOf(Viewer).Host.KeyDown(Key, [ssCtrl]);
  CheckNumber(Viewer.VScrollBarPosition, 0, 'home');
end;

procedure TestSelection;
begin
  Check(Viewer.Find('lorem', False), 'find');
  CheckText(UTF8Encode(Viewer.SelText), 'Lorem', 'found');
  Check(not Viewer.Find('LOREM', True), 'find with case');
  Viewer.SelStart := 0;
  Check(Viewer.Find('한글', False) = False, 'the title is not a part of the text');
  Check(Viewer.Find('합니다', False) = False, 'text that is not there');
  Viewer.SelectAll;
  Viewer.CopyToClipboard;
  Check(Pos('본문에는 굵은 글자', Headless.Clipboard) > 0, 'clipboard');
  Check(Pos('<h1>', Viewer.SelHtml) + Pos('<H1>', Viewer.SelHtml) > 0, 'selected html');
  Viewer.SelLength := 0;
end;

procedure TestMouseSelection;
var
  X, Y: Integer;
  Host: TWidgetHost;
begin
  Viewer.Find('Lorem', True);
  { The caret is behind the text that was found. }
  Viewer.SelLength := 0;
  Viewer.DisplayPosToXY(Viewer.SelStart - Length('Lorem'), X, Y);
  Host := WidgetOf(PagePanel(Viewer)).Host;
  Dec(Y, Viewer.VScrollBarPosition);
  Host.MouseDown(mbLeft, [ssLeft], X, Y + 5);
  Host.MouseMove([ssLeft], X + 40, Y + 5);
  Host.MouseUp(mbLeft, [], X + 40, Y + 5);
  Check((Viewer.SelText <> '') and (Pos(Viewer.SelText, 'Lorem ipsum dolor') = 1),
    'drag: ' + UTF8Encode(Viewer.SelText));
  Headless.Cursor := PagePanel(Viewer).ClientToScreen(Point(X + 5, Y + 5));
  Host.MouseDown(mbLeft, [ssLeft, ssDouble], X + 5, Y + 5);
  Host.MouseUp(mbLeft, [], X + 5, Y + 5);
  CheckText(Trim(UTF8Encode(Viewer.SelText)), 'Lorem', 'double click');
  Viewer.SelLength := 0;
end;

procedure TestLinks;
begin
  Viewer.VScrollBarPosition := 0;
  Events.Stop := True;
  ClickLink(Viewer, 'b.html');
  CheckText(UTF8Encode(Events.Clicked), 'b.html', 'clicked');
  CheckText(UTF8Encode(Events.Covered), 'b.html', 'covered');
  CheckText(UTF8Encode(Viewer.DocumentTitle), '한글 제목', 'a handled click');
  Events.Stop := False;
  ClickLink(Viewer, 'b.html');
  CheckText(UTF8Encode(Viewer.DocumentTitle), '둘째', 'the click opens the page');
  Check(Viewer.HistoryIndex = 0, 'history');
  Viewer.HistoryBack;
  Settle;
  CheckText(UTF8Encode(Viewer.DocumentTitle), '한글 제목', 'back');
end;

procedure TestForm;
var
  Edit: TWinControl;
begin
  Edit := FormControl('n').TheControl as TWinControl;
  CheckText(TEdit(Edit).Text, '홍길동', 'edit');
  WidgetOf(Edit).UserType('!');
  WidgetOf(FormControl('c').TheControl as TWinControl).UserClick;
  WidgetOf(FormControl('m').TheControl as TWinControl).Host.MouseDown(mbLeft, [ssLeft], 5, 5);
  Viewer.FormControlList[0].TheControl;
  ClickAt(FormControl('').TheControl as TWinControl, Point(3, 3));
  WidgetOf(FormControl('').TheControl as TWinControl).UserClick;
  Settle;
  CheckText(UTF8Encode(Events.Action), 'go', 'action');
  CheckText(LowerCase(UTF8Encode(Events.Method)), 'post', 'method');
  CheckText(Events.Results, 'n=!홍길동;p=abc;r=1;s=파랑;m=x;t=여러 줄'#10'둘째;', 'results');
end;

procedure TestPrinting;
var
  Pages: ThtBitmapPrinter;
  I: Integer;
begin
  Viewer.OnPrintFooter := Events.Footer;
  Events.Footers := 0;
  Check(Viewer.NumPrinterPages >= 1, 'count');
  Pages := ThtBitmapPrinter.Create(nil);
  try
    Viewer.PrintPreview(Pages);
    CheckNumber(Pages.PageCount, Viewer.NumPrinterPages, 'pages of the preview');
    Check(Pages.Pages[0].Width > 500, 'size of a page');
  finally
    Pages.Free;
  end;
  Events.Footers := 0;
  Viewer.PrintMaxHPages := 1;
  Viewer.Print(1, 1);
  CheckNumber(Length(Headless.PrintedPages), 1, 'printed');
  CheckNumber(Events.Footers, 1, 'footers');
  if Length(Headless.PrintedPages) > 0 then
  begin
    Check(Pos('HtmlViewer', Headless.PrintedPages[0]) > 0, 'printed text');
    Check(Pos('page 1', Headless.PrintedPages[0]) > 0, 'printed footer');
  end;
  Viewer.LoadFromString('<p>' + ThtString(StringOfChar('x', 40)) + '</p>');
  CheckNumber(Viewer.NumPrinterPages, 1, 'a short page');
  Viewer.OnPrintFooter := nil;
  for I := 1 to 3 do
    Viewer.LoadFromString('<div style="page-break-after:always">1</div><div>2</div>');
  CheckNumber(Viewer.NumPrinterPages, 2, 'a page break');
end;

procedure TestPicture;
var
  Bitmap: TBitmap;
begin
  Viewer.LoadFromString('<body bgcolor=red style="margin:0"><img src="ball.png"></body>');
  Settle;
  Bitmap := Viewer.MakeBitmap(0, 100, 100, 50);
  try
    Check(ColorToRGB(Bitmap.Canvas.Pixels[90, 40]) = clRed, 'background');
  finally
    Bitmap.Free;
  end;
end;

procedure TestEncodings;

  procedure Load(const Source, Wanted, Name: AnsiString);
  var
    Stream: TStringStream;
    S: RawByteString;
  begin
    S := Source;
    Stream := TStringStream.Create('');
    Stream.WriteBuffer(S[1], Length(S));
    Stream.Position := 0;
    try
      Viewer.LoadFromStream(Stream);
    finally
      Stream.Free;
    end;
    Viewer.SelectAll;
    CheckText(Trim(UTF8Encode(Viewer.SelText)), Wanted, Name);
  end;

begin
  Load('<meta charset="utf-8"><p>한글', '한글', 'utf-8');
  Load('<meta charset="euc-kr"><p>'#$C7#$D1#$B1#$DB, '한글', 'euc-kr');
  Load('<meta charset="iso-8859-1"><p>'#$E9, 'é', 'latin 1');
  Load(#$EF#$BB#$BF'<p>한', '한', 'byte order mark');
end;

procedure TestTables;
begin
  Viewer.LoadFromString('<table border=1><tr><td>a<td>b</tr><tr><td colspan=2>c</table>');
  Viewer.SelectAll;
  Check(Pos('c', UTF8Encode(Viewer.SelText)) > 0, 'cells');
  { Broken pages must not stop the program. }
  Viewer.LoadFromString('<table><tr><td><table><td></tr><b><i></b><ul><li></table></p></div><select><option');
  Drawn(PagePanel(Viewer));
  Viewer.LoadFromString('');
  Drawn(PagePanel(Viewer));
  Viewer.Clear;
  Drawn(PagePanel(Viewer));
  Check(True, 'broken pages');
end;

procedure TestFrames;
var
  Frames: TFrameViewer;
  Main: THtmlViewer;
  Left: Integer;
  Control: TWinControl;
begin
  Frames := TFrameViewer.Create(Form);
  Frames.Parent := Form;
  Frames.SetBounds(0, 0, 800, 600);
  Frames.HistoryMaxCount := 10;
  { A name that is not complete works as well. }
  Frames.LoadFromFile(ExtractRelativePath(IncludeTrailingPathDelimiter(GetCurrentDir),
    ExpandFileName(Folder + 'frames.html')));
  Settle;
  CheckText(UTF8Encode(Frames.DocumentTitle), '프레임', 'title of the frames');
  Main := Frames.ViewerFromTarget('main');
  Check(Main <> nil, 'frame main');
  Check(Frames.ViewerFromTarget('menu').Width < 260, 'width of the menu');
  Check(Main.Width > 500, 'width of main');
  ClickLink(Frames.ViewerFromTarget('menu'), 'b.html');
  CheckText(UTF8Encode(Frames.ViewerFromTarget('main').DocumentTitle), '둘째', 'link into another frame');
  Frames.GoBack;
  Settle;
  CheckText(UTF8Encode(Frames.ViewerFromTarget('main').DocumentTitle), '한글 제목', 'back in the frame');
  { The boundary between the frames }
  Control := Frames.ViewerFromTarget('menu').Parent;
  Left := Control.Width;
  Headless.Cursor := Control.ClientToScreen(Point(Left - 1, 50));
  WidgetOf(Control).Host.MouseMove([], Left - 1, 50);
  Check(Control.Cursor = crSizeWE, 'cursor of the boundary');
  WidgetOf(Control).Host.MouseDown(mbLeft, [ssLeft], Left - 1, 50);
  Headless.Cursor := Control.ClientToScreen(Point(Left + 99, 50));
  WidgetOf(Control).Host.MouseMove([ssLeft], Left + 99, 50);
  WidgetOf(Control).Host.MouseUp(mbLeft, [], Left + 99, 50);
  Check(Abs(Control.Width - Left - 100) < 4, 'moved boundary: ' + IntToStr(Control.Width - Left));
  Frames.LoadFromFile(Folder + 'b.html');
  Settle;
  CheckText(UTF8Encode(Frames.DocumentTitle), '둘째', 'a page without frames');
  Frames.GoBack;
  Settle;
  CheckText(UTF8Encode(Frames.DocumentTitle), '프레임', 'back to the frames');
  Frames.Free;
end;

procedure TestBrowser;
var
  Browser: TFrameBrowser;
begin
  Browser := TFrameBrowser.Create(Form);
  Browser.Parent := Form;
  Browser.SetBounds(0, 0, 400, 300);
  Browser.OnGetPostRequest := Events.Request;
  Browser.LoadURL('http://host/dir/a.html');
  Settle;
  Check(Browser.ActiveViewer <> nil, 'viewer');
  ClickLink(Browser.ActiveViewer, 'next.html');
  WidgetOf(Browser.ActiveViewer.FormControlList[1].TheControl as TWinControl).UserClick;
  Settle;
  CheckText(UTF8Encode(Events.Query),
    'http://host/dir/a.html? http://host/dir/next.html? http://host/dir/find.cgi?q=a+b&go=Go ', 'requests');
  Browser.Free;
end;

begin
  Folder := ExtractFilePath(ParamStr(0)) + '../../tests/pages/';
  Application.Initialize;
  Events := TEvents.Create;
  Form := TForm.CreateNew(nil);
  Form.SetBounds(0, 0, 800, 700);
  Viewer := THtmlViewer.Create(Form);
  Viewer.Parent := Form;
  Viewer.Align := alClient;
  Viewer.HistoryMaxCount := 10;
  Viewer.OnHotSpotClick := Events.HotSpotClick;
  Viewer.OnHotSpotCovered := Events.HotSpotCovered;
  Viewer.OnFormSubmit := Events.Submit;
  Form.Show;
  try
    TestPage;
    TestScrolling;
    TestSelection;
    TestMouseSelection;
    TestLinks;
    TestForm;
    TestPrinting;
    TestPicture;
    TestEncodings;
    TestTables;
    TestFrames;
    TestBrowser;
    Form.Free;
    Events.Page.Free;
    Events.Free;
  except
    on E: Exception do
    begin
      Inc(Failed);
      WriteLn('FAILED ', E.ClassName, ': ', E.Message);
      DumpExceptionBackTrace(Output);
    end;
  end;
  WriteLn(Checks, ' checks, ', Failed, ' failed');
  if Failed > 0 then
    Halt(1);
end.
