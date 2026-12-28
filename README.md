# Anonymize.sh not here any more

I have moved Anonymize to a separate repository. Please navigate to <https://github.com/kappapiana/anonymize> to find it again.

# What can you find here?

It's just a collection of random scripts, some can be useful, some are not.


`v4l2wrapper.sh` could be useful: it allows interacting with your camera and exploring the settings you can change. Very useful if you know a bit of digital imaging, improvements could be substantial. A wrapper to v4l2 (Video for Linux 2), a set of libraries to manage webcams.

Save the current writable numeric controls and restore them at startup, for example:

```bash
./v4l2wrapper.sh --export 1 >  ~/.config/camera.conf
./video_set.sh ~/.config/camera.conf 10 1
```

Each line contains one setting such as `brightness=-12`; blank lines and lines starting with `#` are ignored, so you can edit the file by hand. After the filename, `video_set.sh` accepts a delay in seconds (default 10) and a device. Both scripts default to device 0 (`/dev/video0`); use the same device for both commands. Settings the camera refuses at first (e.g. a manual focus value while autofocus is still on) are retried once the others are applied.

A device is either a number (`1` means `/dev/video1`) or a path under `/dev`. Device numbers can change between reboots, so for a startup script prefer the stable name under `/dev/v4l/by-id/` (see `ls -l /dev/v4l/by-id/`), for example:

```bash
./video_set.sh camera.txt 10 /dev/v4l/by-id/usb-My_Camera-video-index0
```
I advise to map a key combination to it, because many videoconferencing applications tend to set the camera independently from the current settings (Teams seems to be inclined to)

## Future

Some of these scripts may one day have a life of their own. Others are just quick & dirty stuff I need without much care as to how they are made. The ones mentioned above have received some more attention and are good candidates to go around. Pretty cool, ain't it?

## Environment

Everything is based on `bash` and targets `Debian` and Debian derivates, chiefly, `Ubuntu`.
