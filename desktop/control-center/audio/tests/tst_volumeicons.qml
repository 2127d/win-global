// SPDX-License-Identifier: MIT
import QtQuick
import QtTest
import ".." as Audio
import "../.." as Control
import "../../VolumeIcon.js" as VolumeIcon

Item {
    width: 500; height: 700
    Audio.Preview { id: preview; width: 418; height: 560 }
    Control.QuickSettingsContent {
        id: quick
        y: 570; width: 418; height: 80
        spec: ({kind: "volume"})
        controller: QtObject {
            property QtObject backend: QtObject {
                property real volume: 0
                property bool muted: false
                property bool volumeAvailable: true
                function toggleMute() { muted = !muted; }
                function setVolume(value) { volume = value; }
            }
        }
    }
    TestCase {
        name: "VolumeIconStages"
        when: windowShown
        function findIn(root,name) {
            if (root.objectName === name) return root;
            for (const child of root.children || []) { const found=findIn(child,name); if(found)return found; }
            return null;
        }
        function test_boundaries_data() {
            return [
                {tag:"zero",level:0,icon:"muted",tint:"normal"},
                {tag:"one",level:1,icon:"low",tint:"normal"},
                {tag:"twenty",level:20,icon:"low",tint:"normal"},
                {tag:"twenty-one",level:21,icon:"medium",tint:"normal"},
                {tag:"fifty",level:50,icon:"medium",tint:"normal"},
                {tag:"fifty-one",level:51,icon:"high",tint:"normal"},
                {tag:"eighty",level:80,icon:"high",tint:"normal"},
                {tag:"eighty-one",level:81,icon:"high-warning",tint:"#f67400"},
                {tag:"hundred",level:100,icon:"high-warning",tint:"#f67400"},
                {tag:"boosted",level:101,icon:"high-danger",tint:"#da4453"},
                {tag:"maximum",level:150,icon:"high-danger",tint:"#da4453"}
            ];
        }
        function test_boundaries(data) {
            preview.fixture.reset();
            preview.fixture.maximumVolume = 150;
            preview.fixture.change("headphones",{volume:data.level,muted:false});
            quick.controller.backend.volume=data.level;quick.controller.backend.muted=false;
            wait(50);
            const output=findIn(preview,"audioMute:headphones"),button=findIn(quick,"muteButton");
            verify(output !== null);verify(button !== null);
            compare(output.icon.name,"audio-volume-"+data.icon);
            compare(button.icon.name,"audio-volume-"+data.icon);
            compare(VolumeIcon.forVolume(data.level,false),"audio-volume-"+data.icon);
            if(data.tint!=="normal") {compare(output.iconTint,data.tint);compare(button.iconTint,data.tint);}
            else compare(VolumeIcon.color(data.level,false,"normal"),"normal");
            // A mute state wins even when the underlying remembered volume is boosted.
            preview.fixture.change("headphones",{muted:true});quick.controller.backend.muted=true;wait(20);
            compare(output.icon.name,"audio-volume-muted");compare(button.icon.name,"audio-volume-muted");
            compare(VolumeIcon.color(data.level,true,"normal"),"normal");
            for (const layout of ["channels", "mixer"]) {
                preview.fixture.layoutMode=layout;
                preview.fixture.change("headphones",{muted:false});
                wait(30);
                const alternate=findIn(preview,"audioMute:headphones");verify(alternate !== null);
                compare(alternate.icon.name,"audio-volume-"+data.icon);
                if(data.tint!=="normal") compare(alternate.iconTint,data.tint);
            }
        }
    }
}
