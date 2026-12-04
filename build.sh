#!/bin/bash

### preparation

spec=./obs-studio.spec
frel=$(rpm -E %fedora)

arch="x86_64"
if [[ "$0" == *"build-arm"* ]]; then
	arch="aarch64"
fi;

if [ "$1" == "all" ]; then
	echo "Building for Fedora Release $(($frel - 1)), ${frel}, and $(($frel + 1)) on ${arch}."
	./build.sh frel $(($frel - 1))
	./build.sh frel $(($frel + 1))
	./build.sh $2
	exit
fi;

if [ "$1" == "frel" ] && [ "$2" != "" ]; then
	frel=$2
	echo ">>>>>>> Fedora ${frel}-${arch} starting."
else
	echo ">>>>>>> Fedora ${frel}-${arch} starting - defaulted."
fi;

# delimited by spaces, every space is a new "field" for cut, hence field 9 for the version/release
mver=$(cat $spec | grep Version\: | cut -d" " -f9)
rver=$(cat $spec | grep Release\: | cut -d" " -f9 | sed -e 's/%{?dist}//')

# insert the client IDs and Hashes from obs-secrets file
if [[ -f "./obs-secrets" ]]; then
	echo "obs-secrets exists"
	if [[ $(cat "./obs-secrets" | grep TWITCH_CLIENTID) ]]; then
		sed --in-place "s/-DTWITCH_CLIENTID='.*'/-DTWITCH_CLIENTID='$(cat "./obs-secrets"| grep TWITCH_CLIENTID | cut -d' ' -f2)'/" $spec
		sed --in-place "s/-DTWITCH_HASH='.*'/-DTWITCH_HASH='$(cat "./obs-secrets"| grep TWITCH_HASH | cut -d' ' -f2)'/" $spec
	fi

	if [[ $(cat "./obs-secrets" | grep RESTREAM_CLIENTID) ]]; then
		sed --in-place "s/-DRESTREAM_CLIENTID='.*'/-DRESTREAM_CLIENTID='$(cat "./obs-secrets"| grep RESTREAM_CLIENTID | cut -d' ' -f2)'/" $spec
		sed --in-place "s/-DRESTREAM_HASH='.*'/-DRESTREAM_HASH='$(cat "./obs-secrets"| grep RESTREAM_HASH | cut -d' ' -f2)'/" $spec
	fi

	if [[ $(cat "./obs-secrets" | grep YOUTUBE_CLIENTID) ]]; then
		sed --in-place "s/-DYOUTUBE_CLIENTID='.*'/-DYOUTUBE_CLIENTID='$(cat "./obs-secrets"| grep -w YOUTUBE_CLIENTID | cut -d' ' -f2)'/" $spec
		sed --in-place "s/-DYOUTUBE_CLIENTID_HASH='.*'/-DYOUTUBE_CLIENTID_HASH='$(cat "./obs-secrets"| grep -w YOUTUBE_CLIENTID_HASH | cut -d' ' -f2)'/" $spec
		sed --in-place "s/-DYOUTUBE_SECRET='.*'/-DYOUTUBE_SECRET='$(cat "./obs-secrets"| grep -w YOUTUBE_SECRET | cut -d' ' -f2)'/" $spec
		sed --in-place "s/-DYOUTUBE_SECRET_HASH='.*'/-DYOUTUBE_SECRET_HASH='$(cat "./obs-secrets"| grep -w YOUTUBE_SECRET_HASH | cut -d' ' -f2)'/" $spec
	fi

fi

set -x
### build phase
rm ./f_downloads/obs-studio-*.tar.gz ./f_downloads/*.patch
tar --exclude-vcs -czf ./f_downloads/obs-studio-$mver.tar.gz ./obs-studio
tar --exclude-vcs -czf ./f_downloads/vst3sdk-"$(cat $spec | grep version_vst3sdk | cut -d" " -f3)".tar.gz ./vst3sdk
spectool -g $spec --directory ./f_downloads --define "_target_cpu $arch"
cp *.patch ./f_downloads
rm -rf ./f_upload/$frel/$arch/
systemd-inhibit --who=Mock --why='build running' \
	mock -r fedora+rpmfusion_nonfree-$frel-$arch --sources=./f_downloads --spec=$spec --resultdir=./f_upload/$frel/$arch/ --rootdir=$(pwd)/mock_root/

pushd ./f_upload/$frel/$arch && \
sha512sum obs-studio-$mver-$rver.fc$frel.$arch.rpm obs-studio-devel-$mver-$rver.fc$frel.$arch.rpm > obs-studio-$mver-$rver.fc$frel.sha512 && \
\
if [ "$1" == "install" ]; then
	sudo dnf install obs-studio-$mver-$rver.fc$frel.$arch.rpm
fi

popd

set +x

### clean up client secrets
# can always do this with the .* quantifier

sed --in-place "s/-DTWITCH_CLIENTID='.*'/-DTWITCH_CLIENTID=''/" $spec
sed --in-place "s/-DTWITCH_HASH='.*'/-DTWITCH_HASH=''/" $spec

sed --in-place "s/-DRESTREAM_CLIENTID='.*'/-DRESTREAM_CLIENTID=''/" $spec
sed --in-place "s/-DRESTREAM_HASH='.*'/-DRESTREAM_HASH=''/" $spec

sed --in-place "s/-DYOUTUBE_CLIENTID='.*'/-DYOUTUBE_CLIENTID=''/" $spec
sed --in-place "s/-DYOUTUBE_CLIENTID_HASH='.*'/-DYOUTUBE_CLIENTID_HASH=''/" $spec
sed --in-place "s/-DYOUTUBE_SECRET='.*'/-DYOUTUBE_SECRET=''/" $spec
sed --in-place "s/-DYOUTUBE_SECRET_HASH='.*'/-DYOUTUBE_SECRET_HASH=''/" $spec

echo "<<<<<<< Fedora ${frel}-${arch} done."
