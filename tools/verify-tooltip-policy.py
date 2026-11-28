#!/usr/bin/env python3
"""Verify platform tooltips and ignored legacy shape settings in isolation."""
import os,sys,tempfile,subprocess,shutil,json,hashlib
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
if '--child' not in sys.argv:
    with tempfile.TemporaryDirectory(prefix='sequoia-tooltip-policy-') as temp:
        base=Path(temp);qml=base/'data/sequoia-eleven/newstuff/qml';qml.mkdir(parents=True)
        for name in ('config','cache','state'): (base/name).mkdir()
        from settings_popup_style import build
        build(qml/'org/kde/desktop')
        glass=qml/'org/sequoia/glass';glass.mkdir(parents=True)
        shutil.copy2(ROOT/'.staging/glass-material/libsequoiaglassplugin.so',glass)
        (glass/'qmldir').write_text('module org.sequoia.glass\noptional plugin sequoiaglassplugin\n')
        core=qml/'org/kde/plasma/core';core.mkdir(parents=True)
        shutil.copy2(ROOT/'themes/application-style/quick/plasma/DialogBackground.qml',core)
        fingerprint=Path('/usr/lib64/qt6/qml/org/kde/desktop/ToolTip.qml')
        (qml/'manifest.json').write_text(json.dumps({'sources':{str(fingerprint):hashlib.sha256(fingerprint.read_bytes()).hexdigest()}}))
        env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',QT_STYLE_OVERRIDE='SequoiaEleven',QT_QPA_PLATFORMTHEME='generic',QT_PLUGIN_PATH=os.environ.get('SEQUOIA_STYLE_PLUGIN_DIR',str(ROOT/'.staging/desktop/usr/lib64/qt6/plugins')),QML_IMPORT_PATH=str(qml),QML2_IMPORT_PATH=str(qml),QT_QUICK_CONTROLS_STYLE='org.kde.desktop')
        for key in ('DATA','CONFIG','CACHE','STATE'):env['XDG_'+key+'_HOME']=str(base/key.lower())
        subprocess.run([sys.executable,__file__,'--child'],env=env,check=True)
    raise SystemExit()
from PySide6.QtWidgets import QApplication,QStyle,QStyleOption,QWidget,QCommonStyle
from PySide6.QtCore import QUrl,QObject,QMetaObject,QPoint,QRect,QSettings,Qt,qInstallMessageHandler
from PySide6.QtQuick import QQuickView
from PySide6.QtQml import QQmlComponent
from PySide6.QtGui import QImage,QPainter
from PySide6.QtTest import QTest
app=QApplication([])
view=QQuickView();component=QQmlComponent(view.engine())
component.setData(b'''import QtQuick
import QtQuick.Controls as C
import org.kde.plasma.core as PC
import org.kde.kirigami as K
Item { width:500; height:300; readonly property real standardRadius: K.Units.cornerRadius; readonly property int topLocation:PC.Types.TopEdge; readonly property int bottomLocation:PC.Types.BottomEdge
 PC.Dialog { mainItem: Item { width:100; height:70 } }
 PC.ToolTipArea { objectName:"area"; width:100; height:40; active:true; location: PC.Types.BottomEdge; mainText:"Firefox" }
 C.ToolTip { objectName:"quickTip"; text:"A longer tooltip for checking rounded rectangle corners"; visible:true }
}''',QUrl())
root=component.create();assert root,component.errors();view.setContent(QUrl(),component,root);view.show();QTest.qWait(200)
# Replacing a native QWidget style must not repeat QML startup registration.
# Exercise both plugins after Controls has already loaded in the same process.
messages=[]
previous=qInstallMessageHandler(lambda kind,context,message:messages.append(message))
try:
    for name in ('SequoiaElevenGlass','SequoiaEleven')*3:
        assert app.setStyle(name) is not None,name
        QTest.qWait(30)
finally:
    qInstallMessageHandler(previous)
assert not any('QQuickStyle::setStyle' in message or 'Cannot install type' in message for message in messages),messages
print('PASS: native material switches preserve initialized QML style')
# The overlay must preserve the actual platform controls byte for byte.
from tooltip_styles import desktop, plasma
from quick_islands import QML
for relative, adapter in [('org/kde/desktop/ToolTip.qml', desktop), ('org/kde/plasma/components/ToolTip.qml', plasma)]:
    stock=(QML/relative).read_text()
    assert adapter(stock)==stock, relative
assert (ROOT/'themes/application-style/quick/plasma/DialogBackground.qml').read_bytes()==(QML/'org/kde/plasma/core/DialogBackground.qml').read_bytes()
print('PASS: standard KDE Quick and Plasma tooltip controls preserved')
quick=root.findChild(QObject,'quickTip')
policy=QSettings(str(Path(os.environ['XDG_CONFIG_HOME'])/'sequoiatooltipsrc'),QSettings.IniFormat)
reference=QCommonStyle()
option=QStyleOption(); widget=QWidget(); option.initFrom(widget); option.rect=QRect(0,0,260,100)
def render(style):
    image=QImage(260,100,QImage.Format_ARGB32_Premultiplied);image.fill(Qt.transparent)
    painter=QPainter(image);style.drawPrimitive(QStyle.PE_PanelTipLabel,option,painter,widget);painter.end()
    return image
expected=render(reference)
for material in ('SequoiaElevenGlass','SequoiaEleven'):
    assert app.setStyle(material) is not None
    for shape in ('pill','rounded','square'):
        for section in ('Applications','Settings','Desktop','RunningApps'):
            policy.setValue('Tooltips/'+section,shape)
        policy.sync();QTest.qWait(180)
        assert render(app.style())==expected,(material,shape)
        bg=quick.property('background')
        assert bg.objectName()!='sequoiaTooltipCapsule'
        assert bg.property('radius')==root.property('standardRadius')
        assert quick.property('padding')==6
    print('PASS:',material,'uses standard Qt rendering; legacy shapes do not affect Qt or Quick')
area=root.findChild(QObject,'area')
QMetaObject.invokeMethod(area,'showToolTip');QTest.qWait(250)
tip=next(w for w in app.allWindows() if w.metaObject().className()=='ToolTipDialog' and w.isVisible())
previewComponent=QQmlComponent(view.engine());previewComponent.setData(b'import QtQuick; Item { property bool isWin:true; implicitWidth:260; implicitHeight:150 }',QUrl());preview=previewComponent.create()
area.setProperty('mainItem',preview);QTest.qWait(150)
assert tip.property('margin') != 12, 'custom panel gap is still applied'
print('PASS: Plasma tooltip and running-app preview open without a forced panel gap')
QMetaObject.invokeMethod(area,'hideToolTip');view.close()
