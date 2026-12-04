#!/bin/bash

spec=./obs-studio.spec

if [ ! -d "obs-studio" ]; then
	git clone git@github.com:obsproject/obs-studio.git obs-studio
fi

if [ ! -d "vst3sdk" ]; then
	git clone git@github.com:steinbergmedia/vst3sdk.git vst3sdk
fi

pushd obs-studio
git reset --hard
git checkout master
git pull
if [[ "$?" != 0 ]]; then
	echo 'git pull failed for obs-studio'
	exit 1
fi
obsVer=$(git tag --list --sort=taggerdate | tail -n1)
git checkout $obsVer
git submodule update --init --recursive
git submodule status
popd

pushd vst3sdk
git reset --hard
git checkout master
git pull
if [[ "$?" != 0 ]]; then
	echo 'git pull failed for vst3sdk'
	exit 1
fi
git checkout "$(cat ../$spec | grep version_vst3sdk | cut -d" " -f3)"
git submodule update --init --recursive
git submodule status
popd

sed "s/###VERSION###/$obsVer/g" tag-template > tag-msg
sed "s/###VERSION###/$obsVer/g" commit-template > commit-msg

obsVer=${obsVer/-/\~}
# bumpspec writes both the Version and Changelog automatically
rpmdev-bumpspec -n $obsVer -c "Update to $obsVer" $spec
# bumpspec always resets to 1 for -n, but we still want to use 11
sed --in-place "s/Release:.*/Release:        11%{?dist}/; s/$obsVer-1$/$obsVer-11/" $spec

if [ "$1" == "cef" ]; then
	sed --in-place "s/%global version_cef .*/%global version_cef $2/" $spec
fi

git add $spec
git diff --staged

vi tag-msg
echo '=== TODO ==='
echo 'git commit -F commit-msg'
echo "git tag v${obsVer/\~/-}-11 -F tag-msg"
echo 'git push --tags'
echo "xdg-open 'https://github.com/mihawk90/obs-studio.spec/tags'"
echo 'dolphin f_upload'
echo 'git push'
