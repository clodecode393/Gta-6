; The Windows installer of San Mirado (Inno Setup 6).  ISCC /DGameVer=4.8 /DSrc=...\Game /DOut=... sanmirado.iss
; It copies files into the folder the player chooses, checks them, makes shortcuts. It starts nothing but the game, asks for
; no administrator, touches no setting of Windows, of Defender or of another antivirus and makes no exceptions there.
#ifndef GameVer
  #define GameVer "0.0"
#endif
[Setup]
AppId={{6E0B9C1E-5C0F-4B52-9C1D-2E6B7A5D4C31}
AppName=San Mirado
AppVersion={#GameVer}
AppVerName=San Mirado {#GameVer}
AppPublisher=San Mirado Project
AppPublisherURL=https://github.com/clodecode393/Gta-6
AppSupportURL=https://github.com/clodecode393/Gta-6/issues
AppUpdatesURL=https://github.com/clodecode393/Gta-6/releases/latest
VersionInfoVersion={#GameVer}
VersionInfoCompany=San Mirado Project
VersionInfoDescription=San Mirado Setup
VersionInfoProductName=San Mirado
DefaultDirName={autopf}\San Mirado
DefaultGroupName=San Mirado
DisableDirPage=no
DisableProgramGroupPage=yes
DisableWelcomePage=no
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog commandline
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir={#Out}
OutputBaseFilename=SanMirado_Setup_{#GameVer}
SetupIconFile=..\..\game\icon.ico
UninstallDisplayIcon={app}\SanMirado.exe
UninstallDisplayName=San Mirado
WizardStyle=modern
Compression=lzma2/max
SolidCompression=yes
CloseApplications=yes
RestartApplications=no
SetupLogging=yes
#ifdef Sign
SignTool=smsign
SignedUninstaller=yes
#endif

[Languages]
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "pl"; MessagesFile: "compiler:Languages\Polish.isl"
Name: "uk"; MessagesFile: "compiler:Languages\Ukrainian.isl"

[CustomMessages]
ru.Blocked=SanMirado не удалось запустить. Защитная программа заблокировала один из файлов. Проверьте уведомления антивируса или обратитесь к разработчикам игры.
en.Blocked=SanMirado could not be started. A security program has blocked one of the files. Check the messages of your antivirus or contact the makers of the game.
pl.Blocked=Nie udało się uruchomić SanMirado. Program ochronny zablokował jeden z plików. Sprawdź powiadomienia antywirusa lub skontaktuj się z twórcami gry.
uk.Blocked=Не вдалося запустити SanMirado. Захисна програма заблокувала один із файлів. Перевірте сповіщення антивіруса або зверніться до розробників гри.
ru.BadFile=Файл не прошёл проверку: %1
en.BadFile=This file did not pass the check: %1
pl.BadFile=Plik nie przeszedł kontroli: %1
uk.BadFile=Файл не пройшов перевірку: %1
ru.Restored=Прежняя версия игры возвращена на место.
en.Restored=The previous version of the game is back in its place.
pl.Restored=Przywrócono poprzednią wersję gry.
uk.Restored=Попередню версію гри повернено на місце.
ru.Broken=Установка не завершена. Скачайте установщик заново с официальной страницы.
en.Broken=The installation is not complete. Download the installer again from the official page.
pl.Broken=Instalacja nie została ukończona. Pobierz instalator ponownie z oficjalnej strony.
uk.Broken=Встановлення не завершено. Завантажте інсталятор знову з офіційної сторінки.
ru.NoStart=Игра не запустилась: %1
en.NoStart=The game did not start: %1
pl.NoStart=Gra się nie uruchomiła: %1
uk.NoStart=Гра не запустилася: %1
ru.Run=Запустить San Mirado
en.Run=Start San Mirado
pl.Run=Uruchom San Mirado
uk.Run=Запустити San Mirado
ru.LowEnd=San Mirado (для слабых компьютеров)
en.LowEnd=San Mirado (for weak computers)
pl.LowEnd=San Mirado (dla słabych komputerów)
uk.LowEnd=San Mirado (для слабких комп'ютерів)
ru.Saves=Удалить также сохранения и настройки игры?
en.Saves=Delete the saved games and settings as well?
pl.Saves=Usunąć także zapisy i ustawienia gry?
uk.Saves=Видалити також збереження та налаштування гри?

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#Src}\*"; DestDir: "{app}"; Excludes: "\saves\*,\config\*"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#Src}\config\*"; DestDir: "{app}\config"; Flags: ignoreversion
Source: "{#Src}\saves\README.txt"; DestDir: "{app}\saves"; Flags: ignoreversion
Source: "{#Src}\files.lst"; Flags: dontcopy

[Icons]
Name: "{group}\San Mirado"; Filename: "{app}\SanMirado.exe"; WorkingDir: "{app}"
Name: "{group}\{cm:LowEnd}"; Filename: "{app}\SanMirado.exe"; Parameters: "--rendering-method gl_compatibility --rendering-driver opengl3 -- --lowend"; WorkingDir: "{app}"
Name: "{group}\{cm:UninstallProgram,San Mirado}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\San Mirado"; Filename: "{app}\SanMirado.exe"; WorkingDir: "{app}"; Tasks: desktopicon

[Code]
var
  Good: Boolean;
  RunBox: TNewCheckBox;

function Keep(Name: String): String;
begin
  Result := ExpandConstant('{app}\previous\') + Name;
end;

{ the version that is there now steps aside: it comes back if the new one does not pass the check }
procedure StepAside;
var
  I: Integer;
  N: String;
begin
  DelTree(ExpandConstant('{app}\previous'), True, True, True);
  for I := 0 to 1 do begin
    if I = 0 then N := 'SanMirado.exe' else N := 'SanMirado.pck';
    if FileExists(ExpandConstant('{app}\') + N) then begin
      ForceDirectories(ExpandConstant('{app}\previous'));
      RenameFile(ExpandConstant('{app}\') + N, Keep(N));
    end;
  end;
end;

function Return: Boolean;
var
  I: Integer;
  N: String;
begin
  Result := FileExists(Keep('SanMirado.exe')) and FileExists(Keep('SanMirado.pck'));
  if Result then
    for I := 0 to 1 do begin
      if I = 0 then N := 'SanMirado.exe' else N := 'SanMirado.pck';
      DeleteFile(ExpandConstant('{app}\') + N);
      Result := RenameFile(Keep(N), ExpandConstant('{app}\') + N) and Result;
    end;
end;

{ every file against its SHA-256; Bad is the first that is not right, Gone when it cannot even be read }
function Check(var Bad: String; var Gone: Boolean): Boolean;
var
  L: TArrayOfString;
  I: Integer;
  P, N, H: String;
begin
  Result := True;
  Bad := '';
  Gone := False;
  ExtractTemporaryFile('files.lst');
  if not LoadStringsFromFile(ExpandConstant('{tmp}\files.lst'), L) then begin
    Result := False;
    Bad := 'files.lst';
    Exit;
  end;
  for I := 0 to GetArrayLength(L) - 1 do
    if Length(L[I]) > 66 then begin
      N := Copy(L[I], 67, Length(L[I]));
      StringChangeEx(N, '/', '\', True);
      P := ExpandConstant('{app}\') + N;
      H := '';
      if FileExists(P) then
        try
          H := GetSHA256OfFile(P);
        except
          H := '';
        end;
      if CompareText(H, Copy(L[I], 1, 64)) <> 0 then begin
        Result := False;
        Bad := N;
        Gone := H = '';
        Log('check: ' + N + ' ' + H);
        Exit;
      end;
    end;
end;

procedure CurStepChanged(Step: TSetupStep);
var
  Bad, T: String;
  Gone: Boolean;
begin
  if Step = ssInstall then
    StepAside;
  if Step = ssPostInstall then begin
    Good := Check(Bad, Gone);
    if Good then
      DelTree(ExpandConstant('{app}\previous'), True, True, True)
    else begin
      if Gone then T := CustomMessage('Blocked') else T := CustomMessage('Broken');
      T := T + #13#10#13#10 + FmtMessage(CustomMessage('BadFile'), [Bad]);
      if Return then
        T := T + #13#10#13#10 + CustomMessage('Restored');
      SuppressibleMsgBox(T, mbError, MB_OK, IDOK);
    end;
  end;
end;

procedure InitializeWizard;
begin
  RunBox := TNewCheckBox.Create(WizardForm);
  RunBox.Parent := WizardForm.FinishedPage;
  RunBox.Left := WizardForm.FinishedLabel.Left;
  RunBox.Top := WizardForm.FinishedLabel.Top + WizardForm.FinishedLabel.Height + ScaleY(8);
  RunBox.Width := WizardForm.FinishedLabel.Width;
  RunBox.Height := ScaleY(20);
  RunBox.Caption := CustomMessage('Run');
  RunBox.Checked := True;
end;

procedure CurPageChanged(Page: Integer);
begin
  if Page = wpFinished then
    RunBox.Visible := Good;
end;

function NextButtonClick(Page: Integer): Boolean;
var
  Code: Integer;
begin
  Result := True;
  if (Page = wpFinished) and Good and RunBox.Checked and not WizardSilent then
    if not ExecAsOriginalUser(ExpandConstant('{app}\SanMirado.exe'), '', ExpandConstant('{app}'), SW_SHOWNORMAL, ewNoWait, Code) then begin
      { 225, 226: Windows says that the file contains something unwanted; 5, 2: it is held back or has been taken away }
      if (Code = 225) or (Code = 226) or (Code = 5) or (Code = 2) or not FileExists(ExpandConstant('{app}\SanMirado.exe')) then
        MsgBox(CustomMessage('Blocked'), mbError, MB_OK)
      else
        MsgBox(FmtMessage(CustomMessage('NoStart'), [SysErrorMessage(Code)]), mbError, MB_OK);
    end;
end;

function GetCustomSetupExitCode: Integer;
begin
  if Good then Result := 0 else Result := 1;
end;

{ saved games stay unless the player says otherwise }
procedure CurUninstallStepChanged(Step: TUninstallStep);
begin
  if Step = usPostUninstall then begin
    DelTree(ExpandConstant('{app}\update'), True, True, True);
    if DirExists(ExpandConstant('{app}\saves')) then
      if SuppressibleMsgBox(CustomMessage('Saves'), mbConfirmation, MB_YESNO or MB_DEFBUTTON2, IDNO) = IDYES then begin
        DelTree(ExpandConstant('{app}\saves'), True, True, True);
        DelTree(ExpandConstant('{app}\config'), True, True, True);
        RemoveDir(ExpandConstant('{app}'));
      end;
  end;
end;
