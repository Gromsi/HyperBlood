// Things of your own that the stage draws among the grass and the trees: a car, an animal, a house. This one is empty; the scene works without it.
// Set `there` to true and give the stage your object (stage.rig = ...) once you have something to draw.
export class Rig {
	there: bool = false;
	/// where the thing stands, as a turn and a place (4 x 4 numbers): now drawn, in the picture before, and at this very moment
	bodyNow: StaticArray<f64> = matNew(); bodyWas: StaticArray<f64> = matNew(); real: StaticArray<f64> = matNew();
	/// for calculated frames: write where it stands at this moment into `real`
	stands(): void {}
	/// called by the main script before a picture is drawn: write places and turns to the graphics card here
	update(s: Stage, dt: f64): void {}
	/// what pushes the air, so that the grass gives way
	push(w: Wind): void {}
	/// which: 3 the depth pass, 5 the picture itself, 7 the shadow of the sun
	draw(p: GPURenderPass, which: i32): void {}
	/// what flies through the air and is see-through: dust, drops
	throwing(s: Stage, p: GPURenderPass): void {}
}
