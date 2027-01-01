# HtmlViewer
> 아띠 스튜디오 패키지로 만든 HtmlViewer. HTML 문서를 폼 안에 보여 주고 인쇄하는 컴포넌트입니다

웹 브라우저 엔진 없이 파스칼 코드만으로 HTML을 그립니다. 도움말, 보고서, 메일 본문처럼 앱이 만든 문서를 보여 주기에 알맞습니다. HTML 4와 CSS 2의 대부분을 알며, 자바스크립트는 실행하지 않습니다.

소스는 [HtmlViewer 11.10](https://github.com/BerndGabriel/HtmlViewer)에서 가져와 아띠 스튜디오의 VCL에 맞게 고쳤습니다. 원본 프로젝트가 만든 공식 패키지는 아닙니다. 바꾼 것은 [원본과 다른 점](#원본과-다른-점)에 있습니다.

## 설치

아띠 스튜디오의 **Component > Install Packages**에서 **Add from GitHub...**를 누르고 `saaksin/htmlviewer`를 더합니다. 팔레트에 **HTML** 쪽이 생깁니다. 필요한 [lcl-compat](https://github.com/SaAkSin/lcl-compat)은 함께 설치됩니다.

폼에 놓지 않고 코드에서만 쓰려면 **Project > Manage Packages...**나 터미널에서 설치합니다.

```sh
arti add saaksin/htmlviewer
```

## 사용 예

```pascal
uses
  HtmlGlobals, HtmlView;

procedure TForm1.FormCreate(Sender: TObject);
begin
  HtmlViewer1.LoadFromString('<h1>주문 내역</h1><p>모두 <b>3건</b>입니다. <a href="order:1024">자세히</a></p>');
end;

procedure TForm1.HtmlViewer1HotSpotClick(Sender: TObject; const SRC: ThtString; var Handled: Boolean);
begin
  { 여기서 처리했으면 HtmlViewer는 그 주소를 열지 않습니다. }
  if Pos('order:', SRC) = 1 then
  begin
    ShowMessage('주문 ' + UTF8Encode(Copy(SRC, 7, MaxInt)));
    Handled := True;
  end;
end;
```

| 컴포넌트 | 하는 일 |
| --- | --- |
| `THtmlViewer` | 문서 하나를 보여 줍니다. HTML, 글, 그림 파일을 엽니다 |
| `TFrameViewer` | 파일에 있는 문서를 프레임까지 보여 줍니다 |
| `TFrameBrowser` | 프레임까지 보여 주되, 문서를 앱이 `OnGetPostRequest`에서 줍니다 |
| `ThtConnectionManager`, `ThtFileConnector`, `ThtResourceConnector` | `file:`, `res:` 주소를 읽습니다 |

- 문서는 `LoadFromFile`, `LoadFromString`, `LoadFromStream`으로 엽니다.
- `OnImageRequest`에서 그림을 데이터베이스 등에서 꺼내 줄 수 있습니다.
- `Find`, `SelectAll`, `CopyToClipboard`, `SelText`로 찾고 복사합니다.
- 폼의 내용은 `OnFormSubmit`으로 옵니다.
- `Print(1, 3)`은 1쪽부터 3쪽까지 인쇄합니다.

인쇄 미리 보기는 쪽마다 그림으로 만듭니다.

```pascal
uses
  HtmlPrinter;

procedure TForm1.PreviewClick(Sender: TObject);
var
  Preview: ThtBitmapPrinter;
begin
  Preview := ThtBitmapPrinter.Create(nil);
  try
    HtmlViewer1.PrintPreview(Preview);
    Image1.Picture.Assign(Preview.Pages[0]);
    Label1.Caption := Format('모두 %d쪽', [Preview.PageCount]);
  finally
    Preview.Free;
  end;
end;
```

## 원본과 다른 점

LCL이나 윈도우 대신 아띠 스튜디오의 VCL을 씁니다.

없는 것:

- 메타파일과 그것을 쓰는 미리 보기 창. 대신 `ThtBitmapPrinter`가 있습니다.
- 끌어 놓기 이벤트, 팔레트(`Palette`, `Dither`), 읽는 동안의 커서(`LoadCursor`)
- 클립보드에는 글만 넣습니다. HTML은 `SelHtml`에서 얻습니다.
- 입력 칸의 안내 글(`placeholder`)은 한 줄짜리 칸에서만 보입니다.
- UTF-7로 쓴 문서

고친 것:

- 윤곽선: 점선과 파선을 둥근 점과 고른 간격으로 그립니다.
- 검은 테두리가 글자색으로 바뀌던 것과, 시스템 색을 쓴 표의 테두리가 사라지던 것
- `<fieldset>`의 테두리가 보이지 않던 것
- 두 번 눌러 고른 낱말이 바로 풀리지 않게 했습니다.
- `is`와 `and`를 함께 쓴 조건에 괄호를 넣었습니다. Free Pascal 3.3.1은 괄호가 없으면 컴파일하지 않습니다.
- `ISO-8859-1`이라고 적힌 문서는 브라우저처럼 `windows-1252`로 읽습니다.

`<button>`은 원본처럼 글로만 보입니다. 단추가 필요하면 `<input type="button">`을 씁니다.

모두 `scripts/arti.patch`에 있습니다.

## 버전

앞의 두 자리는 원본의 버전입니다. 이 패키지에서만 고친 것이 있으면 마지막 자리를 올립니다. 원본의 새 버전을 가져올 때는 태그나 커밋을 적습니다.

```sh
scripts/update.sh bd2ffb86d0f127e1da5bb2988180d8900ce836c7
git diff
tests/run.sh
```

## 시험

Free Pascal 3.2.4나 3.3.1, 아띠 스튜디오의 소스, [lcl-compat](https://github.com/SaAkSin/lcl-compat)이 필요합니다. 옆 폴더에 없으면 `ARTI_STUDIO`와 `LCL_COMPAT`에 위치를 적습니다. 문서를 열어 스크롤, 링크, 찾기, 폼, 인쇄, 프레임을 써 봅니다. 화면 없이 리눅스에서도 됩니다.

```sh
tests/run.sh
```

## 라이선스

[MIT](LICENSE.txt)입니다. 앱에 넣어 배포할 때는 저작권 표시와 라이선스 글을 앱의 정보나 문서에 넣어야 합니다. `src/htmlgif1.pas`의 저작권 표시는 그 파일 안에 따로 있습니다.

HtmlViewer는 L. David Baldwin이 만들었고 Bernd Gabriel이 이어서 관리합니다.
