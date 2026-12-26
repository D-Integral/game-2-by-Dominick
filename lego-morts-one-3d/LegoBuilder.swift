//
//  LegoBuilder.swift
//  lego-morts-one-3d
//
//  Helpers to build LEGO-style blocky objects (bricks, studs, houses).
//

import UIKit
import SceneKit

enum LegoBuilder {

    /// A single LEGO stud (the little round bump on top of a brick).
    static func stud(color: UIColor, radius: CGFloat = 0.16, height: CGFloat = 0.12) -> SCNNode {
        let cyl = SCNCylinder(radius: radius, height: height)
        let mat = SCNMaterial()
        mat.diffuse.contents = color
        cyl.materials = [mat]
        return SCNNode(geometry: cyl)
    }

    /// A LEGO brick: a colored box, optionally with a grid of studs on top.
    /// `emission` makes the brick glow faintly so it stays visible in the dark.
    static func brick(width: CGFloat, height: CGFloat, length: CGFloat,
                      color: UIColor, studs: Bool = false, emission: UIColor? = nil) -> SCNNode {
        let box = SCNBox(width: width, height: height, length: length, chamferRadius: 0.04)
        let mat = SCNMaterial()
        mat.diffuse.contents = color
        if let emission { mat.emission.contents = emission }
        box.materials = [mat]
        let node = SCNNode(geometry: box)

        if studs {
            let spacing: CGFloat = 0.5
            let countX = max(1, Int(width / spacing))
            let countZ = max(1, Int(length / spacing))
            let startX = -CGFloat(countX - 1) * spacing / 2
            let startZ = -CGFloat(countZ - 1) * spacing / 2
            for i in 0..<countX {
                for j in 0..<countZ {
                    let s = stud(color: color)
                    s.position = SCNVector3(Float(startX + CGFloat(i) * spacing),
                                            Float(height / 2 + 0.06),
                                            Float(startZ + CGFloat(j) * spacing))
                    node.addChildNode(s)
                }
            }
        }
        return node
    }

    /// A glowing little window that makes houses look creepy at night.
    private static func window(lit: Bool) -> SCNNode {
        let box = SCNBox(width: 0.55, height: 0.55, length: 0.1, chamferRadius: 0.02)
        let mat = SCNMaterial()
        if lit {
            mat.diffuse.contents = UIColor(red: 1.0, green: 0.82, blue: 0.35, alpha: 1)
            mat.emission.contents = UIColor(red: 0.9, green: 0.65, blue: 0.2, alpha: 1)
        } else {
            mat.diffuse.contents = UIColor(white: 0.04, alpha: 1)
        }
        box.materials = [mat]
        return SCNNode(geometry: box)
    }

    /// A blocky LEGO house with a roof, a door and glowing windows.
    /// Walls are hollow so you can walk inside and see the blood marks.
    static func house(bodyColor: UIColor, roofColor: UIColor, metallic: Bool = false) -> SCNNode {
        let root = SCNNode()
        let w: CGFloat = 3.2
        let h: CGFloat = 3.6
        let l: CGFloat = 3.0
        let t: CGFloat = 0.18

        let bodyColorFinal = metallic ? UIColor(white: 0.72, alpha: 1) : bodyColor
        let bodyEmission = metallic ? UIColor(white: 0.18, alpha: 1) : nil

        func wall(width: CGFloat, length: CGFloat, x: Float, z: Float) {
            let piece = brick(width: width, height: h, length: length, color: bodyColorFinal,
                              studs: false, emission: bodyEmission)
            if metallic, let mat = piece.geometry?.materials.first {
                mat.metalness.contents = 0.95
                mat.roughness.contents = 0.25
                mat.specular.contents = UIColor.white
            }
            piece.position = SCNVector3(x, Float(h / 2), z)
            root.addChildNode(piece)
        }

        wall(width: w, length: t, x: 0, z: Float(-l / 2 + t / 2))
        wall(width: t, length: l, x: Float(-w / 2 + t / 2), z: 0)
        wall(width: t, length: l, x: Float(w / 2 - t / 2), z: 0)
        // Front wall with a door gap in the middle.
        let doorGap: CGFloat = 1.15
        let sideW = (w - doorGap) * 0.5
        wall(width: sideW, length: t, x: Float(-(doorGap + sideW) * 0.5), z: Float(l / 2 - t / 2))
        wall(width: sideW, length: t, x: Float((doorGap + sideW) * 0.5), z: Float(l / 2 - t / 2))
        let lintel = brick(width: doorGap, height: 0.7, length: t, color: bodyColorFinal,
                           studs: false, emission: bodyEmission)
        lintel.position = SCNVector3(0, Float(h - 0.35), Float(l / 2 - t / 2))
        root.addChildNode(lintel)

        let floor = brick(width: w - 0.1, height: 0.06, length: l - 0.1,
                          color: UIColor(white: 0.12, alpha: 1))
        floor.position = SCNVector3(0, 0.03, 0)
        root.addChildNode(floor)

        // Roof (a pyramid sitting on top of the walls)
        let roof = SCNNode(geometry: SCNPyramid(width: w + 0.5, height: 1.7, length: l + 0.5))
        let roofMat = SCNMaterial()
        if metallic {
            roofMat.diffuse.contents = UIColor(white: 0.45, alpha: 1)
            roofMat.metalness.contents = 0.9
            roofMat.roughness.contents = 0.3
            roofMat.emission.contents = UIColor(white: 0.1, alpha: 1)
        } else {
            roofMat.diffuse.contents = roofColor
        }
        roof.geometry?.materials = [roofMat]
        // Sit the pyramid on the walls so the camera is never inside the roof.
        roof.position = SCNVector3(0, Float(h + 0.85), 0)
        root.addChildNode(roof)

        let lamp = SCNNode()
        lamp.light = SCNLight()
        lamp.light?.type = .omni
        lamp.light?.color = UIColor(red: 1.0, green: 0.72, blue: 0.55, alpha: 1)
        lamp.light?.intensity = 280
        lamp.light?.attenuationEndDistance = 7
        lamp.position = SCNVector3(0, 2.8, 0)
        root.addChildNode(lamp)

        // Open doorway so you can walk in and see the blood marks.

        // Two windows, randomly lit so the street feels alive (and scary)
        let leftWindow = window(lit: metallic ? true : Bool.random())
        leftWindow.position = SCNVector3(-0.95, 2.15, Float(l / 2) + 0.02)
        root.addChildNode(leftWindow)

        let rightWindow = window(lit: metallic ? true : Bool.random())
        rightWindow.position = SCNVector3(0.95, 2.15, Float(l / 2) + 0.02)
        root.addChildNode(rightWindow)

        // Soft glow over the metal house so you can spot it at night.
        if metallic {
            let glow = SCNNode()
            glow.light = SCNLight()
            glow.light?.type = .omni
            glow.light?.color = UIColor(white: 0.85, alpha: 1)
            glow.light?.intensity = 350
            glow.light?.attenuationStartDistance = 2
            glow.light?.attenuationEndDistance = 18
            glow.position = SCNVector3(0, 3.5, 0)
            root.addChildNode(glow)
        }

        return root
    }
}
