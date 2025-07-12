include <sakurastd.scad>

// Generated, copy it from OpenSCAD console
_anchors = struct_set([], 
    "test", [[1, 0, 0, 12], [0, 1, 0, 13], [0, 0, 1, 13], [0, 0, 0, 1]]
);

module ReferenceModel() {
    // Import PCB 3D model stl exported by EDA softwares...
    cube(20) {
        // Mark the position of button etc on the PCB
        move([2, 3, 3])
            make_anchor("test");
    }
}

module OurDesign() {
    move([-13,-10,-5]) {
        // Make our shell
        cube([40, 40, 3]) {
            align(TOP)
                rect_tube(size=[40,40], h=10, wall=3);
        }
        
        // And place something on the position of button etc
        at_anchor("test")
            sphere(1.5);
    }
}

%ReferenceModel();

OurDesign();