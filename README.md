# handy-scripts
Collection of handy shell scripts

## switch-screen

Run `./switch-screen work <left monitor serial> <right monitor serial>` or
`./switch-screen home <left monitor serial> <right monitor serial>`.

On Linux, both monitors must be visible to `ddcutil` and respond to the input
source VCP feature before switching starts. If a USB-C-connected Dell U2723QE
is missing from `ddcutil detect` and its DisplayPort-out is not being used for
daisy-chaining, disable MST in the monitor's on-screen menu.
