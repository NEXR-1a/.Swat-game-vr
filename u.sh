set -e
[ "$(git branch --show-current)" = phase7 ]
rm -rf /tmp/p7
unzip -q NE3OB-phase7-complete.zip -d /tmp/p7
rm -rf /tmp/p7/.git /tmp/p7/.github
cp -a /tmp/p7/. .
rm NE3OB-phase7-complete.zip u.sh
git add -A
git commit -m "Phase 7"
git push
echo DONE
