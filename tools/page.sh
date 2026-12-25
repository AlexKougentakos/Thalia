#!/bin/bash
# puts the phone page (tv-app/core/src/phone_app) on the TV box: shows up the next time the app or page opens, no restart
cd "$(dirname "$0")"; A=../tv-app/core/src/phone_app; node --check $A/app.js && tar -C $A -cz . | bash tv.sh 'mkdir -p /usr/share/tvbox-phone && tar -C /usr/share/tvbox-phone -xz --no-same-owner && chmod -R a+rX /usr/share/tvbox-phone && ls /usr/share/tvbox-phone | tr "\n" " "'
