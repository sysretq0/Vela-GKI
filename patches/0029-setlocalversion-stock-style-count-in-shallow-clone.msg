scripts: setlocalversion: keep numeric count in shallow clones

When no tag is available (e.g. a depth-limited CI clone of the kernel
tree), fall back to a zero-padded commit count instead of a bare -g<hash>
suffix. This keeps uname -r in the stock GKI shape:
5.10.x-android12-9-NNNNN-g<hash>.
