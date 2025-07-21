
module Screw25Top(len=10) {
    cyl(h=len, r=2.5/2) {
        align(TOP, inside=true)
            cyl(h=1.5, r=5/2);
    }
}

module Screw25Bottom(len=5) {
    zcyl(h=len, r=2.5/2) {
        align(TOP, inside=true)
            zcyl(h=1.7, r=3.25/2);
    }
}