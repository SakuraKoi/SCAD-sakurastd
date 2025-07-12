include <sakurastd.scad>

// automaticlly explode for 3D print when rendering model
// Use animations to view model slices
assemble([10, 10, 10]) {
    cube(5);
    cyl(r=3, h=10);
}