"""Planches des gladiateurs des Jardins, à partir des vidéos Higgsfield sur fond vert
(docs/higgsfield/anims_jardins/, et anims_dore/ pour le Quartier Doré). Numéros d'images : ceux de la vidéo à 24 i/s.
Usage : python tools/build_gladiators.py [spear ...]   puis   godot --headless --import
Chaque image est recentrée sur le corps ("follow") quand la vidéo déplace le personnage : c'est le jeu qui le déplace."""
import json, os, subprocess, sys, tempfile
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "characters", "enemies")
RES = 3
GAMMA = GAMMA0 = 0.72
# x, y : pieds dans la vidéo (px) ; scale : unités de jeu par px de vidéo
def R(a, b, s=1):
    return list(range(a, b, s))


# "x" absent : centre des pieds sur l'image "ref" de la vidéo (0 par défaut) ; "ground" absent : bas des pieds de cette image
CFG = {
# Le Cœur (monde 8) : les gens du cinéma, figés dans la dernière séance. Vidéos 480p agrandies
"extra": {"scale": 0.205, "gamma": 0.72, "dir": "anims_coeur", "key": "magenta", "anims": {
    "idle": {"v": "fig2", "ref": 96, "f": [0, 1, 2, 3, 4, 3, 2, 1], "fps": 6, "loop": True},
    "walk": {"v": "fig1", "k": 0.7, "ref": 64, "x": "body", "f": R(60, 96, 3), "fps": 12, "loop": True},
    "attack": {"v": "fig2", "solo": True, "f": [2, 5, 6, 8, 10, 14, 17, 18, 22, 24, 28, 32, 36, 42, 44, 45, 47, 48], "fps": 14, "phases": [8, 11]},
    "kick": {"v": "fig2", "solo": True, "f": [54, 56, 58, 60, 62, 64, 66, 68, 70, 72, 74, 76, 80, 83, 84, 86, 88, 90, 92], "fps": 14, "phases": [7, 11]},
    "hurt": {"v": "fig3", "f": [5, 8, 11], "fps": 14},
    "airborne": {"v": "fig3", "follow": True, "lift": 130, "f": [16, 18, 20, 22, 24, 26, 28], "fps": 12},
    "knockdown": {"v": "fig3", "follow": True, "f": [30, 31, 32, 33, 36, 40], "fps": 14},
    "getup": {"v": "fig3", "follow": True, "f": [66, 69, 72, 74, 76, 78, 80, 82, 84, 86, 88, 90, 92, 93, 94, 96], "fps": 14}}},
"usher": {"scale": 0.205, "gamma": 0.8, "dir": "anims_coeur", "key": "green", "anims": {
    "idle": {"v": "ouv1", "f": R(0, 50, 5), "fps": 7, "loop": True},
    "walk": {"v": "ouv1", "x": "body", "f": R(62, 96, 3), "fps": 13, "loop": True},
    "attack": {"v": "ouv2", "solo": True, "f": [40, 47, 50, 52, 54, 56, 57, 60, 61, 62, 66, 70, 74, 77, 78, 79, 80, 84], "fps": 14, "phases": [7, 10]},
    "beam": {"v": "ouv2", "solo": True, "f": [0, 3, 6, 7, 8, 9, 10, 12, 16, 20, 24, 28, 31, 32, 33, 34, 38], "fps": 12, "phases": [6, 12]},
    "hurt": {"v": "ouv3", "f": [5, 8, 12], "fps": 14},
    "airborne": {"v": "ouv3", "follow": True, "lift": 130, "f": [20, 22, 24, 26, 28, 30], "fps": 12},
    "knockdown": {"v": "ouv3", "follow": True, "f": [32, 33, 34, 36, 41, 44], "fps": 14},
    "getup": {"v": "ouv3", "follow": True, "f": [70, 72, 74, 75, 76, 78, 80, 81, 82, 84, 85, 86, 87, 88, 89, 92], "fps": 14}}},
"automat": {"scale": 0.225, "dir": "anims_coeur", "key": "magenta", "anims": {
    "idle": {"v": "auto1", "f": R(0, 52, 5), "fps": 7, "loop": True},
    "walk": {"v": "auto1", "follow": True, "f": R(62, 96, 3), "fps": 12, "loop": True},
    "attack": {"v": "auto2", "f": [0, 4, 6, 8, 10, 14, 18, 20, 21, 34, 35, 36, 37, 38, 40], "fps": 14, "phases": [8, 10]},
    "wind": {"v": "auto2", "f": [44, 46, 48, 50, 54, 58, 62, 66, 70, 74, 77, 79, 81, 83, 85, 87], "fps": 12, "phases": [12, 13]},
    "hurt": {"v": "auto3", "follow": True, "f": [6, 10, 16], "fps": 14},
    "airborne": {"v": "auto3", "follow": True, "lift": 130, "f": [22, 23, 24, 25, 27, 29, 31], "fps": 12},
    "knockdown": {"v": "auto3", "follow": True, "f": [33, 34, 35, 36, 37, 38, 42], "fps": 14},
    "getup": {"v": "auto3", "follow": True, "f": [68, 70, 72, 74, 76, 77, 78, 80, 82, 84, 85, 86, 87, 88, 89, 92], "fps": 14}}},
"clocker": {"scale": 0.215, "gamma": 0.8, "dir": "anims_coeur", "key": "magenta", "anims": {
    "idle": {"v": "horl1", "f": R(0, 52, 5), "fps": 7, "loop": True},
    "walk": {"v": "horl1", "x": "body", "f": R(60, 96, 3), "fps": 12, "loop": True},
    "attack": {"v": "horl2", "solo": True, "f": [54, 57, 58, 59, 60, 61, 64, 65, 68, 72, 78, 84, 86, 87, 88, 90, 94], "fps": 14, "phases": [6, 9]},
    "plant": {"v": "horl2", "solo": True, "f": [0, 3, 4, 6, 8, 12, 18, 20, 22, 24, 28, 32, 36, 40, 44, 46, 47, 48], "fps": 12, "phases": [7, 13]},
    "hurt": {"v": "horl3", "f": [3, 6, 12], "fps": 14},
    "airborne": {"v": "horl3", "follow": True, "lift": 130, "f": [20, 22, 24, 26, 28, 30], "fps": 12},
    "knockdown": {"v": "horl3", "follow": True, "f": [32, 33, 34, 35, 38, 44], "fps": 14},
    "getup": {"v": "horl3", "follow": True, "f": [66, 68, 70, 72, 74, 76, 77, 78, 80, 81, 82, 83, 84, 88], "fps": 14}}},
"stunt": {"scale": 0.215, "gamma": 0.85, "dir": "anims_coeur", "key": "magenta", "anims": {
    "idle": {"v": "casc1", "f": R(0, 54, 6), "fps": 7, "loop": True},
    "walk": {"v": "casc1", "x": "body", "f": R(64, 96, 2), "fps": 17, "loop": True},
    "attack": {"v": "casc2", "erase": [[1262, 0, 1280, 720]], "f": [2, 5, 6, 8, 10, 14, 18, 24, 28, 29, 31, 33, 36, 40, 44, 45, 47, 49, 51, 54], "fps": 14, "phases": [10, 14]},
    "leap": {"v": "casc2", "follow": True, "lift": 110, "f": [61, 65, 68, 69, 71, 73, 75, 77, 79, 81, 82, 83, 84, 86], "fps": 16, "phases": [10, 14]},
    "hurt": {"v": "casc3", "follow": True, "f": [2, 6, 10], "fps": 14},
    "airborne": {"v": "casc3", "follow": True, "lift": 130, "f": [15, 17, 19, 22, 25, 28, 31, 34], "fps": 12},
    "knockdown": {"v": "casc3", "follow": True, "f": [36, 37, 38, 40, 43, 45, 48], "fps": 14},
    "getup": {"v": "casc3", "follow": True, "f": [74, 78, 80, 81, 82, 83, 84, 86, 87, 88, 90, 92, 94], "fps": 14}}},
"camera": {"scale": 0.215, "gamma": 0.85, "dir": "anims_coeur", "key": "magenta", "anims": {
    "idle": {"v": "oper1", "f": R(0, 50, 5), "fps": 7, "loop": True},
    "walk": {"v": "oper1", "x": "body", "f": R(60, 96, 3), "fps": 11, "loop": True},
    "attack": {"v": "oper2", "f": [48, 50, 54, 56, 57, 58, 59, 60, 64, 68, 69, 70, 71, 74, 80, 86, 91, 92, 93, 95], "fps": 14, "phases": [11, 14]},
    "film": {"v": "oper2", "f": [0, 1, 3, 6, 10, 14, 18, 22, 26, 30, 34, 38, 42, 46], "fps": 10, "phases": [9, 10]},
    "hurt": {"v": "oper3", "f": [3, 10, 20], "fps": 14},
    "airborne": {"v": "oper3", "follow": True, "solo": True, "lift": 130, "f": [28, 31, 34, 37, 40, 44], "fps": 12},
    "knockdown": {"v": "oper3", "follow": True, "f": [47, 48, 50, 52, 54, 58], "fps": 14},
    "getup": {"v": "oper3", "follow": True, "f": [72, 73, 75, 77, 79, 80, 81, 82, 83, 85, 87, 90, 94], "fps": 14}}},
"reeler": {"scale": 0.235, "dir": "anims_coeur", "key": "magenta", "anims": {
    "idle": {"v": "bob1", "f": R(0, 54, 6), "fps": 8, "loop": True},
    "walk": {"v": "bob1", "x": "body", "f": R(62, 96, 2), "fps": 16, "loop": True},
    "attack": {"v": "bob2", "f": [4, 8, 10, 12, 14, 16, 20, 22, 23, 24, 25, 28, 34, 42, 50, 54, 55, 56, 58], "fps": 14, "phases": [9, 13]},
    "fold": {"v": "bob2", "f": [60, 62, 64, 66, 68, 70, 72, 74], "fps": 14},
    "roll": {"v": "bob2", "ref": 90, "f": [60, 62, 64, 66, 68, 70, 72, 74] + R(76, 96) * 3 + [74, 72, 70, 68, 66, 64, 62, 60], "fps": 14, "phases": [8, 68]},
    "hurt": {"v": "bob3", "f": [24, 26, 27], "fps": 14},
    "airborne": {"v": "bob3", "follow": True, "lift": 120, "f": [28, 29, 30, 31, 32], "fps": 12},
    "knockdown": {"v": "bob3", "follow": True, "f": [33, 34, 36, 40, 43, 46], "fps": 14},
    "getup": {"v": "bob3", "follow": True, "f": [66, 69, 71, 74, 77, 78, 79, 80, 81, 82, 83, 84, 86, 90], "fps": 14}}},
"counter": {"scale": 0.245, "dir": "anims_coeur", "key": "magenta", "anims": {
    "idle": {"v": "con1", "f": R(0, 52, 5), "fps": 7, "loop": True},
    "walk": {"v": "con1", "x": "body", "f": R(58, 96, 3), "fps": 11, "loop": True},
    "attack": {"v": "con2", "f": [54, 56, 60, 64, 67, 68, 69, 70, 71, 72, 76, 82, 88, 90, 91, 92, 93, 95], "fps": 14, "phases": [7, 11]},
    "smash": {"v": "con2", "f": [2, 4, 5, 6, 9, 11, 14, 18, 23, 24, 28, 29, 31, 36, 42, 45, 46, 47, 48], "fps": 14, "phases": [10, 13]},
    "hurt": {"v": "con3", "f": [5, 9, 16], "fps": 14},
    "airborne": {"v": "con3", "follow": True, "lift": 130, "f": [26, 28, 32, 36], "fps": 12},
    "knockdown": {"v": "con3", "follow": True, "f": [37, 39, 41, 42, 44, 48], "fps": 14},
    "getup": {"v": "con3", "follow": True, "f": [70, 72, 74, 76, 78, 79, 81, 83, 85, 86, 87, 88, 91, 94], "fps": 14}}},
"editor": {"scale": 0.22, "dir": "anims_coeur", "key": "magenta", "anims": {
    "idle": {"v": "mon1", "f": R(0, 54, 6), "fps": 8, "loop": True},
    "walk": {"v": "mon1", "x": "body", "f": R(58, 96, 3), "fps": 13, "loop": True},
    "run": {"v": "mon4", "x": "body", "ref": 52, "f": R(60, 92, 2), "fps": 20, "loop": True},
    "attack": {"v": "mon2", "f": [0, 3, 4, 5, 8, 14, 20, 24, 25, 26, 27, 29, 34, 40, 43, 44, 45, 46, 48], "fps": 14, "phases": [9, 13]},
    "slash": {"v": "mon2", "f": [54, 56, 57, 58, 62, 63, 64, 66, 70, 73, 74, 76, 80, 84, 88, 89, 90, 92, 94], "fps": 14, "phases": [9, 12]},
    "plant": {"v": "mon3", "f": [2, 6, 8, 10, 14, 20, 24, 26, 28, 29, 32, 38, 44, 48, 49, 52], "fps": 14, "phases": [8, 11]},
    "spin": {"v": "mon3", "f": [60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 80], "fps": 18, "phases": [2, 16]},
    "splice": {"v": "mon4", "f": [2, 7, 8, 9, 12, 16, 20, 24, 28, 32, 36, 40, 44, 47, 48, 49, 50, 52], "fps": 12},
    "hurt": {"v": "mon5", "follow": True, "f": [4, 6, 8], "fps": 14},
    "airborne": {"v": "mon5", "follow": True, "lift": 140, "f": [12, 15, 18, 21, 24, 27, 30], "fps": 12},
    "knockdown": {"v": "mon5", "follow": True, "f": [31, 32, 34, 36, 38, 42, 46], "fps": 14},
    "getup": {"v": "mon5", "follow": True, "f": [66, 68, 70, 72, 75, 78, 80, 81, 82, 83, 84, 85, 86, 87, 88, 90, 92], "fps": 14}}},
"marius": {"scale": 0.215, "gamma": 0.72, "dir": "anims_coeur", "key": "magenta", "anims": {
    "idle": {"v": "mar1", "f": R(0, 54, 6), "fps": 7, "loop": True},
    "walk": {"v": "mar1", "x": "body", "f": R(58, 96, 3), "fps": 13, "loop": True},
    "run": {"v": "mar3", "x": "body", "f": R(48, 84, 2), "fps": 20, "loop": True},
    "attack": {"v": "mar2", "f": [0, 0, 3, 4, 6, 12, 20, 30, 32, 33, 35, 37, 40], "fps": 14, "phases": [2, 7]},
    "rise": {"v": "mar2", "f": [46, 49, 51, 52, 55, 55, 64, 66, 68, 70, 74, 78, 86, 88, 90, 92, 94], "fps": 14, "phases": [6, 10]},
    "swing": {"v": "mar3", "f": [0, 2, 3, 4, 6, 7, 13, 14, 18, 24, 28, 30, 32, 34, 38], "fps": 14, "phases": [6, 9]},
    "throw": {"v": "mar4", "f": [4, 7, 9, 11, 14, 17, 19, 20, 24, 30, 36, 38, 41, 44], "fps": 14, "phases": [6, 9]},
    "raise": {"v": "mar4", "f": [47, 49, 51, 53, 56, 60, 64, 68, 72, 76, 80, 82, 84, 87], "fps": 12},
    "conduct": {"v": "mar5", "f": [16, 18, 20, 22, 26, 30, 34, 38, 42, 46, 50, 54, 58], "fps": 10},
    "heart": {"v": "mar5", "f": [58, 60, 62, 64, 68, 72, 76, 80, 84, 88], "fps": 8},
    "hurt": {"v": "mar6", "follow": True, "f": [2, 4, 5], "fps": 14},
    "airborne": {"v": "mar6", "follow": True, "lift": 130, "f": [8, 11, 14, 17, 20, 24, 28], "fps": 12},
    "knockdown": {"v": "mar6", "follow": True, "f": [30, 32, 33, 35, 37, 42], "fps": 14},
    "getup": {"v": "mar6", "follow": True, "f": [64, 66, 69, 72, 75, 78, 81, 83, 84, 85, 86, 87, 88, 90, 92, 94], "fps": 14}}},
"marius2": {"scale": 0.265, "gamma": 0.85, "dir": "anims_coeur", "key": "magenta", "anims": {
    "idle": {"v": "pen1", "f": R(0, 54, 6), "fps": 8, "loop": True},
    "walk": {"v": "pen1", "x": "body", "f": R(58, 96, 3), "fps": 13, "loop": True},
    "run": {"v": "pen5", "x": "body", "f": R(4, 40, 2), "fps": 18, "loop": True},
    "attack": {"v": "pen2", "solo": True, "f": [2, 4, 5, 6, 10, 15, 21, 22, 24, 26, 32, 36, 37, 38, 39, 41, 44], "fps": 14, "phases": [6, 10]},
    "slam": {"v": "pen2", "f": [50, 51, 53, 56, 60, 64, 66, 78, 80, 84, 88, 89, 90, 91, 93], "fps": 14, "phases": [7, 9]},
    "fan": {"v": "pen3", "solo": True, "f": [2, 8, 16, 17, 19, 21, 23, 24, 25, 27, 29, 31, 33, 36, 40, 44], "fps": 12},
    "sweep": {"v": "pen3", "solo": True, "f": [52, 56, 57, 58, 59, 60, 60, 60, 60, 86, 88, 92], "fps": 14, "phases": [5, 9]},
    "plant": {"v": "pen4", "solo": True, "f": [0, 1, 2, 3, 4, 24, 25, 26, 30, 36, 40, 41, 43], "fps": 14, "phases": [5, 8]},
    "raise": {"v": "pen4", "f": [44, 46, 48, 50, 53, 58, 64, 70, 76, 82, 88, 90, 91, 92, 94], "fps": 10},
    "hurt": {"v": "pen6", "f": [3, 8, 16], "fps": 14},
    "airborne": {"v": "pen6", "follow": True, "lift": 160, "f": [24, 32, 40, 48], "fps": 12},
    "knockdown": {"v": "pen6", "follow": True, "f": [53, 56, 60, 67, 69, 71, 74, 80], "fps": 12},
    "getup": {"v": "pen6", "follow": True, "f": [74, 71, 69, 67, 63, 60, 56, 54, 53, 52, 50, 46], "fps": 12}}},
# Les légendes des cuves. samourai_1 est un gros plan coupé aux genoux : son pas glissé vient du retour en garde de samourai_2
"samurai": {"scale": 0.215, "gamma": 0.62, "dir": "anims_kairos", "key": "magenta", "anims": {
    "idle": {"v": "samourai_3", "ref": 96, "f": [86, 88, 90, 92, 94, 96, 94, 92, 90, 88], "fps": 7, "loop": True},
    "walk": {"v": "samourai_2", "follow": True, "f": [30, 38, 40, 41, 42, 44, 46, 50, 46, 44, 42, 41, 40, 38], "fps": 16, "loop": True},
    "attack": {"v": "samourai_2", "solo": True, "f": [0, 2, 4, 8, 10, 14, 18, 22, 26, 28, 30, 34, 38, 40, 42, 44, 48], "fps": 14, "phases": [8, 11]},
    "slash": {"v": "samourai_2", "solo": True, "f": [48, 50, 54, 56, 58, 60, 62, 64, 66, 70, 74, 76, 78, 82, 86, 88, 90, 91, 92, 94], "fps": 14, "phases": [10, 13]},
    "hurt": {"v": "samourai_3", "solo": True, "f": [6, 8, 10], "fps": 14},
    "airborne": {"v": "samourai_3", "follow": True, "lift": 140, "f": [12, 14, 16, 18, 20, 22, 24], "fps": 12},
    "knockdown": {"v": "samourai_3", "follow": True, "f": [26, 27, 28, 30, 34, 38], "fps": 14},
    "getup": {"v": "samourai_3", "follow": True, "f": [66, 68, 70, 72, 74, 76, 78, 80, 82, 83, 84, 85, 86, 90], "fps": 14}}},
"cowboy": {"scale": 0.2, "gamma": 0.7, "dir": "anims_kairos", "key": "magenta", "anims": {
    "idle": {"v": "cowboy_1", "ref": 10, "f": R(10, 50, 4), "fps": 7, "loop": True},
    "walk": {"v": "cowboy_1", "x": "body", "f": R(60, 78, 2), "fps": 13, "loop": True},
    "attack": {"v": "cowboy_2", "solo": True, "f": [50, 51, 52, 53, 54, 56, 60, 66, 70, 74, 75, 76, 80, 84, 88, 90, 92, 94], "fps": 14, "phases": [9, 12]},
    "shoot": {"v": "cowboy_2", "solo": True, "f": [0, 1, 2, 3, 4, 6, 10, 12, 16, 18, 20, 22, 24, 28, 10, 12, 16, 18, 20, 26], "fps": 14, "phases": [6, 14]},
    "hurt": {"v": "cowboy_2", "f": [51, 52, 52], "fps": 14},
    "airborne": {"v": "cowboy_3", "k": 0.82, "follow": True, "lift": 150, "f": [28, 30, 32, 34, 36, 38, 40, 42], "fps": 12},
    "knockdown": {"v": "cowboy_3", "k": 0.85, "ref": 60, "follow": True, "f": [44, 45, 46, 48, 50, 54], "fps": 14},
    "getup": {"v": "cowboy_3", "k": 0.93, "ref": 96, "follow": True, "f": [72, 76, 77, 78, 80, 82, 84, 86, 88, 90, 91, 92, 93, 94], "fps": 14}}},
"wrestler": {"scale": 0.228, "dir": "anims_kairos", "key": "magenta", "anims": {
    "idle": {"v": "catcheur_1", "f": R(0, 50, 5), "fps": 8, "loop": True},
    "walk": {"v": "catcheur_1", "x": "body", "plant": True, "f": R(56, 78, 2), "fps": 13, "loop": True},
    "attack": {"v": "catcheur_2", "f": [48, 50, 52, 53, 54, 58, 64, 70, 74, 75, 76, 78, 82, 86, 90, 92, 93, 94], "fps": 14, "phases": [9, 12]},
    "lariat": {"v": "catcheur_2", "f": [0, 2, 3, 4, 6, 8, 10, 12, 14, 16, 17, 18, 20, 24, 28, 32, 33, 34, 35, 36], "fps": 14, "phases": [9, 15]},
    "hurt": {"v": "catcheur_3", "solo": True, "f": [8, 10, 14], "fps": 14},
    "airborne": {"v": "catcheur_3", "follow": True, "lift": 150, "f": [16, 18, 22, 26, 30, 34, 36, 38], "fps": 12},
    "knockdown": {"v": "catcheur_3", "follow": True, "f": [39, 40, 41, 42, 44, 48], "fps": 14},
    "getup": {"v": "catcheur_3", "follow": True, "f": [70, 72, 74, 76, 78, 80, 82, 84, 86, 88, 90, 92, 93, 94], "fps": 14}}},
"astro": {"scale": 0.215, "dir": "anims_kairos", "key": "magenta", "anims": {
    "idle": {"v": "astronaute_1", "f": R(0, 50, 5), "fps": 7, "loop": True},
    "walk": {"v": "astronaute_1", "follow": True, "f": R(60, 82, 2), "fps": 12, "loop": True},
    "attack": {"v": "astronaute_2", "f": [0, 2, 4, 5, 6, 8, 10, 12, 14, 16, 18, 19, 20, 21, 22, 23, 24, 34, 35, 36, 37, 38], "fps": 14, "phases": [9, 17]},
    "leap": {"v": "astronaute_2", "solo": True, "plant": True, "f": [42, 44, 46, 48, 50, 52, 54, 58, 62, 66, 70, 74, 78, 80, 82, 84, 85, 86, 88, 90, 91, 92, 93, 94], "fps": 14, "phases": [15, 18]},
    "hurt": {"v": "astronaute_3", "ref": 6, "solo": True, "f": [2, 6, 12], "fps": 14},
    "airborne": {"v": "astronaute_3", "solo": True, "follow": True, "lift": 150, "f": [22, 24, 26, 28, 30, 34, 36, 38], "fps": 12},
    "knockdown": {"v": "astronaute_3", "solo": True, "follow": True, "f": [39, 39, 58, 60, 62], "fps": 14},
    "getup": {"v": "astronaute_3", "solo": True, "follow": True, "f": [66, 69, 70, 72, 74, 76, 78, 80, 82, 84, 85, 86, 88, 90], "fps": 14}}},
# Cité Kairos (480p agrandies, fond magenta)
"guard": {"scale": 0.292, "dir": "anims_kairos", "key": "magenta", "anims": {
    "idle": {"v": "vigile_1", "f": R(0, 40, 4), "fps": 7, "loop": True},
    "walk": {"v": "vigile_1", "f": R(42, 76, 2), "fps": 14, "loop": True},
    "bash": {"v": "vigile_2", "f": [2, 4, 5, 6, 8, 12, 16, 18, 19, 20, 22, 26, 32, 40, 47, 48, 49, 50], "fps": 14, "phases": [8, 11]},
    "attack": {"v": "vigile_2", "f": [50, 51, 52, 53, 54, 58, 62, 64, 65, 66, 68, 72, 78, 84, 85, 86, 88, 92], "fps": 14, "phases": [8, 11]},
    "block": {"v": "vigile_2", "f": [0, 2, 4, 5, 6, 8, 10], "fps": 14},
    "hurt": {"v": "vigile_3", "k": 0.74, "f": [2, 4, 6], "fps": 14},
    "broken": {"v": "vigile_3", "k": 0.74, "f": [8, 10, 14, 18], "fps": 10},
    "airborne": {"v": "vigile_3", "k": 0.74, "follow": True, "lift": 140, "f": [19, 20, 22, 26, 30, 33, 35], "fps": 12},
    "knockdown": {"v": "vigile_3", "k": 0.74, "follow": True, "f": [36, 37, 38, 40, 44], "fps": 14},
    "getup": {"v": "vigile_3", "k": 0.74, "follow": True, "f": [64, 66, 70, 72, 73, 74, 76, 78, 80, 84, 85, 86, 88, 92], "fps": 14}}},
"tracker": {"scale": 0.2, "dir": "anims_kairos", "key": "magenta", "anims": {
    "idle": {"v": "traqueur_1", "f": R(0, 60, 5), "fps": 8, "loop": True},
    "walk": {"v": "traqueur_1", "x": "body", "f": R(66, 77), "fps": 20, "loop": True},
    "attack": {"v": "traqueur_2", "follow": True, "f": [2, 8, 10, 12, 13, 14, 15, 16, 18, 19, 32, 36, 40, 42], "fps": 14, "phases": [4, 8]},
    "thrust": {"v": "traqueur_2", "f": [43, 60, 62, 64, 66, 68, 70, 71, 76, 78, 82, 86, 88, 90, 92], "solo": True, "fps": 14, "phases": [6, 9]},
    "hurt": {"v": "traqueur_3", "solo": True, "follow": True, "f": [7], "fps": 14},
    "airborne": {"v": "traqueur_3", "solo": True, "follow": True, "lift": 140, "f": [8, 12, 16, 20, 24, 28, 31], "fps": 12},
    "knockdown": {"v": "traqueur_3", "follow": True, "f": [33, 34, 36, 38, 40, 42, 46], "fps": 14},
    "getup": {"v": "traqueur_3", "follow": True, "f": [64, 66, 68, 70, 72, 73, 74, 76, 78, 80, 81, 84], "fps": 14}}},
"exo": {"scale": 0.265, "dir": "anims_kairos", "key": "magenta", "anims": {
    "idle": {"v": "exo_2", "ref": 56, "f": [54, 56, 58, 60, 62, 60, 58, 56], "fps": 6, "loop": True},
    "walk": {"v": "exo_1", "k": 1.351, "ref": 0, "f": R(46, 75, 2), "fps": 12, "loop": True},
    "attack": {"v": "exo_2", "f": [1, 2, 3, 4, 5, 6, 10, 16, 22, 24, 25, 26, 28, 32, 40, 48, 49, 50, 51, 52], "fps": 14, "phases": [10, 13]},
    "missiles": {"v": "exo_2", "ref": 56, "f": [62, 64, 65, 66, 67, 68, 70, 74, 78, 82, 86, 88, 89, 90, 92], "fps": 14, "phases": [6, 11]},
    "hurt": {"v": "exo_3", "f": [2, 6, 10], "fps": 14},
    "airborne": {"v": "exo_3", "follow": True, "lift": 160, "f": [12, 14, 18, 22, 26, 30, 32], "fps": 12},
    "knockdown": {"v": "exo_3", "follow": True, "f": [33, 34, 36, 38, 40, 42, 46], "fps": 14},
    "getup": {"v": "exo_3", "follow": True, "f": [72, 74, 76, 78, 80, 82, 83, 84, 86, 88, 90, 92], "fps": 14}}},
"sniper": {"scale": 0.195, "dir": "anims_kairos", "key": "magenta", "anims": {
    "idle": {"v": "tireur_1", "f": R(0, 60, 5), "fps": 8, "loop": True},
    "walk": {"v": "tireur_1", "x": "body", "f": R(66, 90, 2), "fps": 15, "loop": True},
    # tireur_2 est un gros plan : le recul vient des premières images du coup reçu
    "attack": {"v": "tireur_3", "f": [0, 0, 0, 0, 1, 2, 3, 2, 1, 0], "fps": 14, "phases": [4, 7]},
    "hurt": {"v": "tireur_3", "f": [4, 6, 10], "fps": 14},
    "airborne": {"v": "tireur_3", "follow": True, "lift": 140, "f": [14, 18, 22, 26, 30, 34, 36], "fps": 12},
    "knockdown": {"v": "tireur_3", "follow": True, "f": [38, 40, 41, 42, 43, 44, 46, 50], "fps": 14},
    "getup": {"v": "tireur_3", "follow": True, "f": [72, 74, 76, 78, 80, 81, 82, 84, 85, 86, 88, 90, 94], "fps": 14}}},
"hound": {"scale": 0.185, "dir": "anims_kairos", "key": "magenta", "anims": {
    "idle": {"v": "molosse_1", "f": R(0, 56, 5), "fps": 8, "loop": True},
    "walk": {"v": "molosse_1", "follow": True, "f": R(72, 83), "fps": 22, "loop": True},
    "attack": {"v": "molosse_2", "follow": True, "f": [2, 4, 8, 14, 18, 20, 21, 22, 24, 27, 30, 32, 33, 34, 36, 38, 58, 76, 84, 92], "fps": 14, "phases": [6, 14]},
    "bite": {"v": "molosse_2", "f": [92, 58, 40, 46, 52, 58, 60, 61, 62, 64, 66, 68, 70, 72, 74, 76, 80, 88], "fps": 14, "phases": [5, 14]},
    "hurt": {"v": "molosse_3", "solo": True, "f": [7, 9, 12], "fps": 14},
    "airborne": {"v": "molosse_3", "follow": True, "lift": 110, "f": [16, 18, 22, 28, 34, 38, 40], "fps": 12},
    "knockdown": {"v": "molosse_3", "follow": True, "f": [41, 42, 43, 44, 46], "fps": 14},
    "getup": {"v": "molosse_3", "follow": True, "f": [68, 70, 72, 74, 76, 78, 80, 82, 84, 88], "fps": 14}}},
"chemist": {"scale": 0.193, "dir": "anims_kairos", "key": "magenta", "anims": {
    "idle": {"v": "laborantin_1", "f": R(0, 60, 5), "fps": 8, "loop": True},
    "walk": {"v": "laborantin_1", "x": "body", "f": R(66, 94, 2), "fps": 13, "loop": True},
    "throw": {"v": "laborantin_2", "solo": True, "f": [0, 1, 2, 3, 4, 8, 14, 20, 25, 26, 27, 28, 32, 38, 42, 43, 44, 46], "fps": 14, "phases": [8, 10]},
    "attack": {"v": "laborantin_2", "solo": True, "f": [44, 46, 52, 55, 56, 60, 66, 70, 71, 72, 76, 84, 88, 92, 93, 94], "fps": 14, "phases": [8, 11]},
    "hurt": {"v": "laborantin_3", "f": [2, 6, 10], "solo": True, "fps": 14},
    "airborne": {"v": "laborantin_3", "follow": True, "lift": 140, "f": [17, 18, 20, 24, 28, 32, 34], "fps": 12},
    "knockdown": {"v": "laborantin_3", "follow": True, "f": [35, 36, 38, 40, 42, 44, 48], "fps": 14},
    "getup": {"v": "laborantin_3", "follow": True, "f": [70, 72, 76, 78, 79, 80, 81, 82, 84, 86, 87, 88], "fps": 14}}},
"flyer": {"scale": 0.2, "dir": "anims_kairos", "key": "magenta", "anims": {
    "idle": {"v": "voltigeur_1", "f": R(0, 40, 4), "fps": 9, "loop": True},
    "walk": {"v": "voltigeur_1", "follow": True, "ground": 612, "f": R(74, 94, 2), "fps": 12, "loop": True},
    "bomb": {"v": "voltigeur_2", "solo": True, "f": [2, 6, 7, 8, 10, 14, 20, 26, 28, 30, 32, 36, 40, 42, 44, 88], "fps": 14, "phases": [8, 11]},
    "attack": {"v": "voltigeur_2", "ref": 0, "f": [44, 45, 46, 48, 52, 56, 57, 58, 59, 60, 64, 70, 76, 80, 81, 82, 83, 84, 88], "fps": 14, "phases": [7, 14]},
    # voltigeur_3 : gros plan jusqu'à l'image 35
    "hurt": {"v": "voltigeur_2", "ref": 0, "f": [45, 46, 48], "fps": 14},
    "airborne": {"v": "voltigeur_3", "ref": 60, "follow": True, "lift": 130, "f": [36, 37, 38], "fps": 10},
    "knockdown": {"v": "voltigeur_3", "ref": 60, "follow": True, "f": [39, 40, 42, 44, 48], "fps": 14},
    "getup": {"v": "voltigeur_3", "ref": 60, "follow": True, "f": [74, 78, 79, 80, 81, 82, 84, 86, 88, 89, 90, 91, 92], "fps": 14}}},
"regent": {"scale": 0.182, "dir": "anims_kairos", "key": "magenta", "anims": {
    "idle": {"v": "regente_1", "f": R(0, 48, 4), "fps": 9, "loop": True},
    "walk": {"v": "regente_1", "f": R(52, 76, 2), "fps": 15, "loop": True},
    # les autres clips la montrent plus petite que le premier
    "attack": {"v": "regente_2", "k": 1.41, "f": [2, 5, 7, 8, 9, 10, 16, 22, 24, 26, 27, 28, 32, 38, 44, 48, 49, 50, 88, 92], "fps": 14, "phases": [9, 12]},
    "thrust": {"v": "regente_2", "k": 1.41, "ref": 0, "f": [90, 88, 86, 54, 58, 62, 64, 66, 67, 68, 72, 76, 80, 84, 86, 88, 90], "fps": 14, "phases": [8, 11]},
    "hurt": {"v": "regente_3", "k": 1.41, "f": [2, 6, 10], "fps": 14},
    "airborne": {"v": "regente_3", "k": 1.41, "follow": True, "lift": 130, "f": [16, 20, 26, 32, 38, 42], "fps": 12},
    "knockdown": {"v": "regente_3", "k": 1.41, "follow": True, "f": [43, 44, 45, 46, 48, 50, 52, 54], "fps": 14},
    "getup": {"v": "regente_3", "k": 1.41, "follow": True, "f": [70, 72, 73, 74, 75, 76, 78, 80, 82, 83, 84, 86, 88], "fps": 14}}},
# ses pouvoirs, à part : temps arrêté, rembobinage, bond, toupie, charge planée
"regent2": {"scale": 0.182, "dir": "anims_kairos", "key": "magenta", "anims": {
    "idle": {"v": "regente_1", "f": R(0, 48, 4), "fps": 9, "loop": True},
    "stop": {"v": "regente_4", "k": 1.41, "f": [0, 1, 2, 3, 4, 5, 6, 7, 8, 14, 20, 28], "fps": 14},
    "rewind": {"v": "regente_4", "k": 1.41, "ref": 0, "f": [52, 54, 56, 58, 60, 62, 63, 64, 68, 72, 76, 80, 84], "fps": 14},
    "release": {"v": "regente_4", "k": 1.41, "ref": 0, "f": [84, 85, 86, 87, 88, 89, 90, 92], "fps": 14},
    "leap": {"v": "regente_6", "k": 1.41, "ref": 0, "f": [0, 1, 2, 3, 4, 5, 6, 10, 14, 18, 22, 24, 25, 26, 27, 28, 30, 33, 36, 40, 46, 54], "fps": 14, "phases": [11, 15]},
    "spin": {"v": "regente_6", "k": 1.41, "ref": 80, "f": [54, 56, 57, 58, 59, 60, 61, 62, 64, 66, 68, 69, 70, 71, 72, 74, 76, 80], "fps": 14, "phases": [4, 13]},
    "charge": {"v": "regente_5", "k": 0.84, "ref": 62, "x": "body", "f": [50, 58, 62, 66, 70, 78], "fps": 16, "loop": True}}},
# Le Patron, boss final (480p agrandies). patron_4 est cadrée plus serré et coupe la semelle ; les images à éclairs peints sont sautées
"patron": {"scale": 0.215, "dir": "anims_kairos", "key": "magenta", "anims": {
    "idle": {"v": "patron_1", "f": R(0, 48, 4), "fps": 8, "loop": True},
    "walk": {"v": "patron_1", "f": R(68, 92, 2), "fps": 14, "loop": True},
    "attack": {"v": "patron_2", "f": [2, 3, 4, 5, 6, 10, 16, 22, 24, 25, 37, 38, 39, 40, 41, 42, 44], "fps": 14, "phases": [8, 11]},
    "upper": {"v": "patron_2", "f": [50, 51, 52, 53, 54, 58, 62, 64, 68, 70, 74, 80, 86, 88, 89, 90, 92], "fps": 14, "phases": [8, 11]},
    "leap": {"v": "patron_5", "f": [0, 2, 3, 4, 6, 8, 10, 12, 16, 22, 28, 30, 40, 42, 44, 46, 47, 48, 49, 50], "fps": 14, "phases": [12, 14]},
    "spin": {"v": "patron_5", "f": [52, 54, 55, 56, 57, 58, 59, 60, 61, 62, 64, 68, 76, 84, 91, 92, 93, 94], "fps": 14, "phases": [6, 11]},
    "order": {"v": "patron_6", "f": [2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 38, 42, 46, 50, 56, 58, 60, 62], "fps": 14},
    "transform": {"v": "patron_6", "f": [62, 64, 66, 68, 70, 72, 74, 76, 80, 84, 88, 92], "fps": 12},
    "charge": {"v": "patron_4", "k": 0.585, "shoe": [590, 655, 775, 720], "pad": 8, "ref": 0, "ground": 727, "x": "body", "f": R(0, 10), "fps": 20, "loop": True},
    "hurt": {"v": "patron_2", "f": [8, 14, 20], "fps": 14},
    "airborne": {"v": "patron_3", "follow": True, "lift": 150, "f": [10, 14, 18, 22, 24, 26, 28], "fps": 12},
    "knockdown": {"v": "patron_3", "follow": True, "f": [31, 32, 34, 36, 38, 40, 42, 46], "fps": 14},
    "getup": {"v": "patron_3", "follow": True, "f": [66, 70, 71, 72, 73, 74, 76, 78, 80, 82, 83, 84, 85, 86, 90], "fps": 14}}},
"patron2": {"scale": 0.245, "dir": "anims_kairos", "key": "magenta", "anims": {
    "idle": {"v": "colosse_1", "f": R(0, 48, 4), "fps": 9, "loop": True},
    "walk": {"v": "colosse_1", "f": R(66, 78), "fps": 15, "loop": True},
    "attack": {"v": "colosse_2", "f": [2, 3, 4, 5, 6, 10, 16, 24, 26, 28, 32, 36, 38, 39, 40, 41, 42, 44], "fps": 14, "phases": [7, 10]},
    "beam": {"v": "colosse_2", "f": [46, 48, 50, 52, 53, 54, 56, 60, 64, 70, 78, 84, 88, 89, 90, 92], "fps": 14, "phases": [6, 9]},
    "hurt": {"v": "colosse_3", "f": [6, 10, 16], "fps": 14},
    "airborne": {"v": "colosse_3", "follow": True, "lift": 160, "f": [20, 22, 24, 26, 30, 32, 34], "fps": 12},
    "knockdown": {"v": "colosse_3", "follow": True, "f": [36, 37, 38, 40, 42, 46], "fps": 14},
    "getup": {"v": "colosse_3", "follow": True, "f": [66, 70, 71, 72, 74, 76, 78, 80, 82, 83, 84, 86, 90], "fps": 14}}},
# Métro (vidéos 480p agrandies)
"batter": {"scale": 0.19, "dir": "anims_metro", "anims": {
    "idle": {"v": "batteur_1", "f": R(0, 57, 5), "fps": 8, "loop": True},
    "walk": {"v": "batteur_1", "f": R(62, 94, 2), "fps": 15, "loop": True},
    "attack": {"v": "batteur_2", "f": [4, 6, 8, 12, 16, 18, 20, 22, 24, 28, 34, 37, 38, 40], "fps": 14, "phases": [6, 9]},
    "smash": {"v": "batteur_2", "f": [44, 46, 48, 52, 58, 64, 66, 68, 70, 72, 78, 84, 89, 92, 95], "fps": 14, "phases": [7, 9]},
    "hurt": {"v": "batteur_3", "f": [4, 10, 16], "fps": 14},
    "airborne": {"v": "batteur_3", "follow": True, "lift": 140, "f": [20, 24, 30, 36, 39, 41], "fps": 12},
    "knockdown": {"v": "batteur_3", "follow": True, "f": [42, 43, 44, 45, 47, 50], "fps": 14},
    "getup": {"v": "batteur_3", "follow": True, "f": [74, 76, 78, 80, 82, 84, 86, 87, 88, 92], "fps": 14}}},
"chains": {"scale": 0.212, "dir": "anims_metro", "anims": {
    "idle": {"v": "colosse_1", "f": R(0, 60, 5), "fps": 8, "loop": True},
    "walk": {"v": "colosse_1", "plant": True, "f": R(64, 96, 2), "fps": 13, "loop": True},
    "attack": {"v": "colosse_2", "f": [2, 6, 10, 11, 12, 13, 14, 16, 18, 22, 30, 36, 38, 40], "fps": 14, "phases": [6, 9]},
    "smash": {"v": "colosse_2", "f": [46, 48, 50, 52, 56, 62, 68, 70, 72, 74, 80, 88, 91, 92, 94, 96], "fps": 14, "phases": [7, 9]},
    "hurt": {"v": "colosse_3", "solo": True, "f": [8, 12, 18], "fps": 14},
    "airborne": {"v": "colosse_3", "follow": True, "lift": 150, "f": [22, 26, 30, 34, 36, 38], "fps": 12},
    "knockdown": {"v": "colosse_3", "follow": True, "f": [39, 40, 42, 44, 48], "fps": 14},
    "getup": {"v": "colosse_3", "follow": True, "f": [72, 74, 78, 80, 82, 84, 86, 87, 88, 92], "fps": 14}}},
# boss_2 est cadrée plus serré et coupe la semelle : "pad" rallonge les bottes de quelques pixels
"rail": {"scale": 0.235, "dir": "anims_metro", "anims": {
    "idle": {"v": "boss_1", "f": R(0, 57, 5), "fps": 8, "loop": True},
    "walk": {"v": "boss_1", "follow": True, "f": R(70, 94, 2), "fps": 14, "loop": True},
    "attack": {"v": "boss_2", "k": 0.676, "pad": 32, "solo": True, "ref": 48, "f": [2, 6, 8, 12, 16, 19, 20, 22, 24, 28, 34, 40, 44, 46, 48], "fps": 14, "phases": [7, 10]},
    "thrust": {"v": "boss_2", "k": 0.676, "pad": 32, "ref": 48, "f": [48, 50, 52, 56, 60, 62, 63, 64, 66, 70, 74, 78, 80, 82, 84], "fps": 14, "phases": [7, 9]},
    "slam": {"v": "boss_4", "f": [2, 4, 6, 8, 14, 18, 20, 22, 24, 28, 32, 34, 40, 46, 48, 94, 95, 96], "fps": 14, "phases": [7, 9]},
    "order": {"v": "boss_4", "f": [50, 51, 52, 53, 54, 58, 62, 66, 67, 68, 70, 74, 78, 84, 90, 91, 92, 93, 94, 96], "fps": 14},
    "charge": {"v": "boss_5", "k": 0.85, "ref": 2, "x": "body", "f": R(0, 6), "fps": 24, "loop": True},
    "rage": {"v": "boss_6", "f": [0, 2, 4, 8, 12, 14, 15, 16, 18, 20, 22, 24, 26, 28, 30, 31, 32, 34, 40], "fps": 14},
    "leap": {"v": "boss_6", "f": [42, 44, 46, 48, 50, 52, 54, 58, 62, 64, 65, 66, 68, 70, 74, 76, 78, 80, 82, 84], "fps": 14, "phases": [10, 13]},
    "hurt": {"v": "boss_3", "f": [4, 6, 9], "fps": 14},
    "airborne": {"v": "boss_3", "follow": True, "lift": 150, "f": [12, 18, 24, 28, 32, 35], "fps": 12},
    "knockdown": {"v": "boss_3", "follow": True, "f": [36, 38, 40, 42, 44, 46, 48], "fps": 14},
    "getup": {"v": "boss_3", "follow": True, "f": [72, 73, 74, 76, 78, 80, 84, 86, 88, 90], "fps": 14}}},
# patineuse_1 : les images 0 à 56 sont un gros plan, et un trait noir court sous les roulettes ensuite
"roller": {"scale": 0.175, "dir": "anims_metro", "anims": {
    "idle": {"v": "patineuse_2", "f": [0, 2, 4, 6, 8, 6, 4, 2], "fps": 6, "loop": True},
    "walk": {"v": "patineuse_1", "ref": 76, "x": "body", "k": 0.8, "ground": 638, "erase": [[0, 637, 1280, 720]], "f": R(76, 88), "fps": 16, "loop": True},
    "attack": {"v": "patineuse_2", "f": [8, 10, 11, 12, 16, 18, 19, 20, 22, 26, 32, 35, 36, 38, 40], "fps": 14, "phases": [7, 10]},
    "tackle": {"v": "patineuse_2", "f": [40, 41, 42, 46, 52, 58, 66, 68, 70, 74, 80, 86, 90, 91, 92, 95], "fps": 14, "phases": [7, 13]},
    "hurt": {"v": "patineuse_3", "follow": True, "solo": True, "plant": True, "f": [7], "fps": 14},
    "airborne": {"v": "patineuse_3", "follow": True, "solo": True, "lift": 140, "f": [9, 12, 16, 22, 26, 30, 33], "fps": 12},
    "knockdown": {"v": "patineuse_3", "follow": True, "f": [36, 37, 38, 40, 43, 46, 48, 52], "fps": 14},
    "getup": {"v": "patineuse_3", "follow": True, "f": [66, 68, 70, 72, 74, 78, 80, 82, 86, 88, 90, 92], "fps": 14}}},
# "k" : la vidéo montre le personnage un peu plus petit que la première ; on compense
"croupier": {"scale": 0.193, "dir": "anims_dore", "anims": {
    "idle": {"v": "croupiere_1", "f": R(0, 36, 3), "fps": 9, "loop": True},
    "walk": {"v": "croupiere_1", "f": R(64, 100, 2), "fps": 17, "loop": True},
    "throw": {"v": "croupiere_1", "f": [115, 116, 117, 118, 124, 134, 137, 138, 140, 143, 152, 162, 172, 173, 174, 176, 178], "erase_from": {138: 700, 140: 700}, "fps": 14, "phases": [6, 8]},
    "attack": {"v": "croupiere_3", "k": 1.032, "ref": 51, "f": [52, 53, 54, 55, 58, 66, 77, 78, 79, 80, 84, 92, 97, 98, 99, 100, 101, 102, 105], "fps": 14, "phases": [7, 11]},
    "dodge": {"v": "croupiere_3", "k": 1.032, "follow": True, "f": [8, 11, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 27, 29, 30, 31, 32, 33, 35, 38, 39, 41], "fps": 60},
    "hurt": {"v": "croupiere_2", "k": 1.067, "f": [4, 6, 10], "fps": 14},
    "airborne": {"v": "croupiere_2", "k": 1.067, "follow": True, "lift": 140, "f": R(24, 35, 2), "fps": 12},
    "knockdown": {"v": "croupiere_2", "k": 1.067, "follow": True, "f": [36, 37, 38, 39, 41, 42, 45, 50], "fps": 14},
    "getup": {"v": "croupiere_2", "k": 1.067, "follow": True, "f": [71, 72, 74, 80, 82, 83, 84, 85, 86, 88, 90, 94, 97, 98, 99, 102], "fps": 14}}},
"aurelio2": {"scale": 0.235, "dir": "anims_dore", "anims": {
    "charge": {"v": "aurelio_6", "k": 0.985, "f": R(17, 31), "fps": 24, "loop": True},
    "idle": {"v": "aurelio_4", "k": 0.985, "f": R(0, 24, 3), "fps": 7, "loop": True},
    "walk": {"v": "aurelio_4", "k": 0.985, "f": R(36, 84, 2), "fps": 15, "loop": True},
    "attack": {"v": "aurelio_4", "k": 0.985, "f": [95, 97, 98, 99, 101, 105, 111, 112, 113, 114, 116, 118, 126, 136, 146, 148, 150, 152, 154, 158, 162], "fps": 14, "phases": [8, 12]},
    "hurt": {"v": "aurelio_5", "k": 1.075, "f": [3, 5, 11], "fps": 14},
    "airborne": {"v": "aurelio_5", "k": 1.075, "follow": True, "lift": 140, "f": R(21, 41, 3), "fps": 12},
    "knockdown": {"v": "aurelio_5", "k": 1.075, "follow": True, "f": [42, 43, 44, 45, 46, 48, 52], "fps": 14},
    "getup": {"v": "aurelio_5", "k": 1.075, "follow": True, "f": [73, 75, 77, 79, 81, 84, 90, 94, 96, 98, 101, 105, 107, 109, 112], "fps": 14}}},
"vault": {"scale": 0.242, "dir": "anims_dore", "anims": {
    "idle": {"v": "coffre_1", "f": R(0, 36, 3), "fps": 7, "loop": True},
    "walk": {"v": "coffre_1", "f": R(64, 104, 2), "fps": 14, "loop": True},
    "attack": {"v": "coffre_1", "f": [115, 117, 119, 120, 122, 124, 127, 132, 136, 138, 141, 142, 143, 145, 148, 156, 170, 173, 175, 177, 178, 180, 182, 184], "fps": 14, "phases": [10, 14]},
    "block": {"v": "coffre_3", "k": 0.929, "f": [5, 6, 8, 12, 20, 34, 40, 41, 42], "fps": 14},
    "bash": {"v": "coffre_3", "k": 0.929, "f": [53, 54, 55, 56, 58, 64, 67, 68, 69, 70, 71, 73, 80, 90, 98, 101, 103, 105, 108], "fps": 14, "phases": [8, 12]},
    "hurt": {"v": "coffre_2", "k": 1.04, "f": [4, 6, 9], "fps": 14},
    "airborne": {"v": "coffre_2", "k": 1.04, "follow": True, "lift": 150, "f": R(21, 46, 3), "fps": 14},
    "knockdown": {"v": "coffre_2", "k": 1.04, "follow": True, "f": [48, 49, 50, 51, 53, 55, 57, 60], "fps": 14},
    "getup": {"v": "coffre_2", "k": 1.04, "follow": True, "f": [82, 84, 86, 88, 90, 92, 93, 97, 99, 101, 105, 106, 107, 109, 110, 111, 112, 114], "fps": 14}}},
"aurelio": {"scale": 0.235, "dir": "anims_dore", "anims": {
    "idle": {"v": "aurelio_1", "f": R(0, 36, 3), "fps": 8, "loop": True},
    "walk": {"v": "aurelio_1", "f": R(79, 102, 1), "fps": 22, "loop": True},
    "attack": {"v": "aurelio_1", "f": [121, 123, 124, 126, 127, 133, 139, 140, 141, 143, 150, 160, 170, 179, 180, 181, 184], "fps": 14, "phases": [7, 10]},
    "order": {"v": "aurelio_3", "f": [3, 5, 6, 7, 9, 12, 14, 15, 16, 18, 20, 22, 24, 27, 29, 30, 31, 33], "fps": 14},
    "rage": {"v": "aurelio_3", "f": [40, 42, 44, 48, 52, 53, 54, 57, 59, 60, 62, 64, 66, 68, 70, 72, 74, 78, 82, 86, 90, 94, 96, 97, 98, 99, 100, 102, 104, 108, 112, 116, 118, 120, 126, 132], "fps": 14},
    "hurt": {"v": "aurelio_2", "k": 1.111, "f": [2, 4, 10], "fps": 14},
    "airborne": {"v": "aurelio_2", "k": 1.111, "follow": True, "lift": 150, "f": R(28, 41, 2), "fps": 12},
    "knockdown": {"v": "aurelio_2", "k": 1.111, "follow": True, "f": [41, 42, 43, 44, 45, 46, 48, 50, 54], "fps": 14},
    "getup": {"v": "aurelio_2", "k": 1.111, "follow": True, "f": [71, 72, 73, 75, 78, 80, 81, 83, 85, 87, 88, 91, 97, 100, 101, 103, 104, 105, 108], "fps": 14}}},
"gunner": {"scale": 0.182, "dir": "anims_dore", "anims": {
    "idle": {"v": "porteflingue_1", "f": R(0, 36, 3), "fps": 8, "loop": True},
    "walk": {"v": "porteflingue_1", "f": R(68, 113, 2), "fps": 15, "loop": True},
    "attack": {"v": "porteflingue_1", "f": [119, 121, 123, 124, 126, 136, 144, 146, 148, 152, 154, 155, 157, 158, 160, 162, 166, 172, 174, 175, 176, 178, 182], "fps": 14, "phases": [6, 16]},
    "hurt": {"v": "porteflingue_2", "f": [3, 6, 11], "fps": 14},
    "airborne": {"v": "porteflingue_2", "follow": True, "lift": 150, "f": R(27, 44, 2), "fps": 12},
    "knockdown": {"v": "porteflingue_2", "follow": True, "f": [44, 45, 46, 47, 48, 50, 52, 54, 60], "fps": 14},
    "getup": {"v": "porteflingue_2", "follow": True, "f": [78, 80, 81, 82, 83, 84, 87, 88, 89, 90, 93, 94, 95, 96, 100], "fps": 14}}},
"spear": {"scale": 0.185, "anims": {
    "idle": {"v": "lancier_1", "f": R(0, 36, 3), "fps": 8, "loop": True},
    "walk": {"v": "lancier_1", "f": R(50, 96, 2), "fps": 14, "loop": True},
    "attack": {"v": "lancier_1", "f": [119, 120, 126, 134, 142, 143, 144, 146, 148, 154, 162, 174, 175, 177, 181], "fps": 14, "phases": [6, 8]},
    "hurt": {"v": "lancier_2", "f": [6, 8, 10], "fps": 14},
    "airborne": {"v": "lancier_2", "follow": True, "lift": 150, "f": R(24, 40, 2), "fps": 12},
    "knockdown": {"v": "lancier_2", "follow": True, "f": [39, 40, 42, 44, 46, 48, 50, 52, 54], "fps": 14},
    "getup": {"v": "lancier_2", "follow": True, "f": [76, 78, 80, 82, 84, 86, 92, 98, 100, 101, 102, 103, 104, 108], "fps": 14}}},
"net": {"scale": 0.19, "anims": {
    "idle": {"v": "retiaire_1", "f": R(0, 36, 3), "fps": 8, "loop": True},
    "walk": {"v": "retiaire_1", "f": R(68, 100, 2), "fps": 15, "loop": True},
    "attack": {"v": "retiaire_1", "f": [126, 128, 130, 136, 142, 144, 147, 150, 156, 164, 171, 174, 177, 183, 188], "fps": 14, "phases": [6, 9]},
    "throw": {"v": "retiaire_3", "f": [6, 7, 8, 9, 11, 13, 15, 17, 19, 21, 48, 49, 60, 66, 72, 78, 84, 87, 92], "fps": 14, "phases": [11, 12]},
    "hurt": {"v": "retiaire_2", "f": [5, 7, 10], "fps": 14},
    "airborne": {"v": "retiaire_2", "follow": True, "lift": 150, "f": R(33, 47, 2), "fps": 12},
    "knockdown": {"v": "retiaire_2", "follow": True, "f": [48, 50, 51, 53, 55, 57, 60, 66], "fps": 14},
    "getup": {"v": "retiaire_2", "follow": True, "f": [88, 91, 93, 95, 97, 99, 101, 103, 105, 107, 108, 111], "fps": 14}}},
"shield": {"scale": 0.205, "anims": {
    "idle": {"v": "myrmillon_1", "f": R(0, 36, 3), "fps": 7, "loop": True},
    "walk": {"v": "myrmillon_1", "f": R(58, 90, 2), "fps": 11, "loop": True},
    "attack": {"v": "myrmillon_1", "f": [119, 123, 125, 129, 135, 141, 144, 147, 153, 162, 171, 174, 177, 183], "fps": 14, "phases": [6, 8]},
    "bash": {"v": "myrmillon_3", "f": [45, 48, 51, 56, 62, 72, 75, 78, 84, 93, 102, 105, 108, 112, 117], "fps": 14, "phases": [6, 9]},
    "block": {"v": "myrmillon_3", "f": [6, 9, 24, 27, 30, 36, 43], "fps": 14},
    "hurt": {"v": "myrmillon_2", "f": [5, 7, 9], "erase": [[690, 405, 788, 492]], "fps": 14},
    "airborne": {"v": "myrmillon_2", "follow": True, "lift": 150, "f": R(24, 41, 2), "fps": 12},
    "knockdown": {"v": "myrmillon_2", "follow": True, "f": [42, 43, 45, 47, 49, 52, 56, 60], "fps": 14},
    "getup": {"v": "myrmillon_2", "follow": True, "f": [81, 83, 84, 86, 88, 91, 94, 99, 102, 104, 106, 108, 112], "fps": 14}}},
"varron": {"scale": 0.23, "anims": {
    "idle": {"v": "varron_1", "f": R(0, 36, 3), "fps": 8, "loop": True},
    "walk": {"v": "varron_1", "f": R(63, 115, 2), "fps": 16, "loop": True},
    "attack": {"v": "varron_1", "f": [117, 122, 124, 128, 133, 138, 146, 148, 152, 160, 168, 174, 178, 180, 184, 190], "fps": 14, "phases": [6, 8]},
    "block": {"v": "varron_3", "f": [6, 24, 27, 30, 36, 44, 53], "fps": 14},
    "rage": {"v": "varron_3", "f": [48, 53, 55, 56, 57, 61, 62, 64, 68, 72, 76, 80, 84, 87, 89, 91, 93, 94, 95, 96, 97, 98, 99, 102, 106, 111, 117, 126], "fps": 14},
    "hurt": {"v": "varron_2", "f": [5, 7, 10], "fps": 14},
    "airborne": {"v": "varron_2", "follow": True, "lift": 160, "f": [50, 51, 52], "fps": 12},
    "knockdown": {"v": "varron_2", "follow": True, "f": [54, 56, 58, 60, 61, 62, 63, 66], "fps": 14},
    "getup": {"v": "varron_2", "follow": True, "f": [99, 102, 104, 107, 110, 113, 116, 119, 124, 130, 132, 133, 134, 135, 140], "fps": 14}}},
# lion de guerre de Varron ; k compense le lion qui rapetisse vers la fin
"lion": {"scale": 0.165, "anims": {
    "idle": {"v": "lion_1", "ref": 92, "k": 1.2, "follow": True, "f": [86, 88, 90, 92, 94, 96, 94, 92, 90, 88], "fps": 7, "loop": True},
    "walk": {"v": "lion_1", "ref": 8, "follow": True, "f": R(2, 12), "fps": 21, "loop": True},
    "attack": {"v": "lion_1", "ref": 8, "follow": True, "f": [44, 45, 46, 47, 48, 50, 53, 56, 60, 61, 62, 63, 65, 67, 70, 73, 76, 78, 79, 80, 81, 82], "fps": 14, "phases": [10, 18]},
    # lion_2 (480p, agrandie) : les images 0 à 19 sont un gros plan, inutilisables
    "hurt": {"v": "lion_2", "ref": 21, "k": 1.2, "follow": True, "f": [20, 22, 24], "fps": 12},
    "airborne": {"v": "lion_2", "k": 1.2, "follow": True, "lift": 120, "f": R(25, 35, 1), "fps": 14},
    "knockdown": {"v": "lion_2", "ref": 50, "k": 1.2, "follow": True, "f": [35, 36, 37, 39, 40, 41, 42, 43, 44, 46, 50], "fps": 20},
    "getup": {"v": "lion_2", "ref": 90, "k": 1.2, "follow": True, "f": [56, 60, 61, 62, 63, 64, 66, 70, 73, 75, 77, 78, 79, 80, 82], "fps": 14}}},
"varron2": {"scale": 0.23, "anims": {
    # course de charge, sabres au clair : au-delà de l'image 10, la vidéo lui invente une troisième épée
    "charge": {"v": "varron_6", "ref": 4, "x": "body", "f": R(0, 11), "fps": 24, "loop": True},
    "idle": {"v": "varron_3", "ref": 144, "f": R(108, 144, 3), "fps": 9, "loop": True},
    "walk": {"v": "varron_4", "ref": 144, "f": R(15, 55, 2), "fps": 17, "loop": True},
    "attack": {"v": "varron_4", "ref": 144, "f": [78, 83, 84, 87, 93, 105, 108, 110, 112, 116, 121, 126, 132, 136, 138, 141], "fps": 14, "phases": [6, 9]},
    "hurt": {"v": "varron_5", "f": [6, 8, 11], "fps": 14},
    "airborne": {"v": "varron_5", "follow": True, "lift": 160, "f": R(22, 44, 3), "fps": 12},
    "knockdown": {"v": "varron_5", "follow": True, "f": [45, 46, 48, 49, 51, 53, 55, 60], "fps": 14},
    "getup": {"v": "varron_5", "follow": True, "f": [74, 76, 78, 82, 87, 89, 92, 96, 99, 101, 102, 104, 108, 114], "fps": 14}}},
}


def feet(r):
    """centre et bas des pieds : les deux blocs opaques du bas de l'image"""
    m = r[..., 3] > 128
    y = np.where(m.sum(1) > 6)[0].max()
    x = np.where(m[y - 22:y + 1].any(0))[0]
    return (x.min() + x.max()) / 2.0, y + 1



def key(a, fine=False):
    """fond vert (ou magenta) -> transparence, sans liseré de la couleur du fond"""
    a = a.astype(np.float32)
    mag = KEY == "magenta"
    g = np.minimum(a[..., 0], a[..., 2]) - a[..., 1] if mag else a[..., 1] - np.maximum(a[..., 0], a[..., 2])
    al = np.clip((70 - g) / 45, 0, 1)
    m = Image.fromarray((al * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))
    al = np.minimum(al, np.maximum(np.asarray(m) / 255.0, 0))
    if fine:
        al = np.clip((70 - g) / 45, 0, 1)          # filet : les mailles fines ne passent pas au filtre
    if mag:
        for c in (0, 2): a[..., c] -= np.maximum(g, 0)
    else:
        a[..., 1] = np.minimum(a[..., 1], np.maximum(a[..., 0], a[..., 2]) * 1.02)
    a = 255.0 * np.clip(a / 255.0, 0, 1) ** GAMMA      # éclairci : le jeu renforce les contrastes, il se perdait dans l'ombre
    # ce qui touche le bord gauche ou droit de la vidéo finit en pointes au lieu d'être tranché net
    h, w = al.shape
    zig = 5 + 9 * np.abs(((np.arange(h) / 9.0) % 2) - 1)
    for side in (0, 1):
        edge = al[:, :3] if side == 0 else al[:, -3:]
        if (edge > 0.4).any():
            d = np.arange(w) if side == 0 else w - 1 - np.arange(w)
            al = al * np.clip((d[None, :] - zig[:, None]) / 2.0, 0, 1)
    top = np.where(al[1] > 0.4)[0]                    # lame coupée par le haut de la vidéo : on lui refait une pointe
    if 0 < top.size < 60:
        c, half = top.mean(), top.size / 2.0 + 3
        y = np.arange(int(half * 3))[:, None]
        x = np.arange(w)[None, :]
        near = np.abs(x - c) < half * 3
        al[:y.size] *= np.where(near, np.clip((y / 2.6 - np.abs(x - c - y * 0.25) + 2), 0, 1), 1)
    return np.dstack([a, al * 255])


def body_x(al):
    """centre du corps : les colonnes épaisses (la lance, fine, ne compte pas)"""
    th = (al > 128).sum(0)
    w = np.where(th > 34, th, 0).astype(float)
    return float((w * np.arange(w.size)).sum() / max(1.0, w.sum()))


DIR = "anims_jardins"
KEY = "green"


def frames(video, idx, tmp, fine=False):
    d = os.path.join(tmp, video)
    if not os.path.isdir(d):
        os.makedirs(d)
        subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(ROOT, "docs", "higgsfield", DIR, video + ".mp4"), "-vf", "scale=1280:720:flags=lanczos", "-start_number", "0", os.path.join(d, "f%03d.png")], check=True)
    return [key(np.asarray(Image.open(os.path.join(d, "f%03d.png" % i)).convert("RGB")), fine) for i in idx]


def build(k, cfg, tmp):
    global DIR, KEY, GAMMA
    DIR = cfg.get("dir", "anims_jardins")
    GAMMA = cfg.get("gamma", GAMMA0)
    KEY = cfg.get("key", "green")
    os.makedirs(os.path.join(OUT, k), exist_ok=True)
    man = {"anims": {}}
    # écart entre le centre du corps et celui des pieds, en garde : les images recentrées finissent pile sur l'attente
    i0 = frames(cfg["anims"]["idle"]["v"], [cfg["anims"]["idle"].get("ref", 0)], tmp)[0]
    off = body_x(i0[..., 3]) - feet(i0)[0]
    for name, s in cfg["anims"].items():
        fr = frames(s["v"], s["f"], tmp, k == "net")
        rf = frames(s["v"], [s.get("ref", 0)], tmp)[0]
        if "shoe" in s:                              # le bas de l'image coupe le pied d'appui : on y repose la chaussure d'une image entière
            bx0, by0, bx1, by1 = s["shoe"]
            sh = rf[by0:by1, bx0:bx1].copy()
            sh[..., 3] *= ndimage.gaussian_filter((ndimage.binary_opening(sh[..., :3].max(-1) < 95, iterations=2)).astype(np.float32), 1.0)
            hx = bx0 + int(np.where(sh[:12, :, 3] > 60)[1].mean()) if (sh[:12, :, 3] > 60).any() else (bx0 + bx1) // 2
            for r in fr:
                low = r[-14:-4]
                on = np.where((low[..., 3] > 128).mean(0) > 0.6)[0]
                if len(on) == 0 or low[:, on, :3].max(-1).mean() < 95: continue      # la chaussure est déjà là
                x = int(on.mean()) - hx + bx0
                a = sh[..., 3:] / 255.0
                z = r[by0:by1, x:x + bx1 - bx0]
                z[..., :3] = z[..., :3] * (1 - a) + sh[..., :3] * a
                z[..., 3:] = np.maximum(z[..., 3:], sh[..., 3:])
        if "pad" in s:                               # la bande du bas s'étire vers le bas : les bottes retrouvent leur semelle
            def sole(r, n=s["pad"], b=36):
                r[-3:] = r[-6:-3]
                e = np.dstack([np.asarray(Image.fromarray(r[-b:, :, c]).resize((r.shape[1], b + n), Image.BILINEAR)) for c in range(4)])
                e[-3:, :, 3] *= 0.4
                return np.vstack([r[:-b], e])
            fr, rf = [sole(r) for r in fr], sole(rf)
        fx, ground = feet(rf)
        if s.get("x") == "body":                     # sur place, mais les pieds courent : milieu du corps sur toute la boucle
            s["x"] = float(np.mean([body_x(q[..., 3]) for q in fr])) - off / s.get("k", 1)
        for ex0, ey0, ex1, ey1 in s.get("erase", []):
            for r in fr:
                r[ey0:ey1, ex0:ex1, 3] = 0
        if s.get("solo"):                            # éclats d'impact peints par la vidéo : on ne garde que le personnage
            for r in fr:
                lb, n_ = ndimage.label(r[..., 3] > 40)
                if n_ > 1: r[..., 3] *= ndimage.binary_dilation(lb == 1 + np.argmax(ndimage.sum(r[..., 3], lb, range(1, n_ + 1))), iterations=2)
        crops = []
        for j, n in enumerate(s["f"]):               # carte déjà partie : c'est le jeu qui la dessine
            if n in s.get("erase_from", {}):
                fr[j][:, s["erase_from"][n]:, 3] = 0
        for r in fr:
            al = r[..., 3]
            ax = body_x(al) - off / s.get("k", 1) if s.get("follow") else s.get("x", fx)
            ay = s.get("ground", ground)
            if s.get("plant"):                       # la vidéo le fait sautiller : chaque image repose sur le sol
                ay = feet(r)[1]
            if "lift" in s:                         # en l'air : hauteur du corps constante, le jeu gère l'altitude
                rows = np.where((al > 128).sum(1) > 40)[0]
                ay = (rows.min() + rows.max()) / 2 + s["lift"]
            crops.append((r, ax, ay))
        # boîte commune, en px de vidéo relatifs aux pieds
        x0 = min(np.where((r[..., 3] > 8).any(0))[0].min() - ax for r, ax, ay in crops) - 4
        x1 = max(np.where((r[..., 3] > 8).any(0))[0].max() - ax for r, ax, ay in crops) + 4
        y0 = min(np.where((r[..., 3] > 8).any(1))[0].min() - ay for r, ax, ay in crops) - 4
        y1 = max(np.where((r[..., 3] > 8).any(1))[0].max() - ay for r, ax, ay in crops) + 4
        sc = cfg["scale"] * s.get("k", 1)
        w, h = int(np.ceil((x1 - x0) * sc)), int(np.ceil((y1 - y0) * sc))
        cols = max(1, min(len(crops), 8192 // (w * RES)))
        rows = (len(crops) + cols - 1) // cols
        sheet = Image.new("RGBA", (w * RES * cols, h * RES * rows))
        for i, (r, ax, ay) in enumerate(crops):
            p = r.copy(); p[..., :3] *= p[..., 3:] / 255.0
            # fenêtre (éventuellement hors de l'image) puis réduction propre
            W, H = int(round(w / sc)), int(round(h / sc))
            pad = np.zeros((H, W, 4), np.float32)
            sx, sy = int(round(ax + x0)), int(round(ay + y0))
            ux0, uy0 = max(0, sx), max(0, sy)
            ux1, uy1 = min(p.shape[1], sx + W), min(p.shape[0], sy + H)
            pad[uy0 - sy:uy1 - sy, ux0 - sx:ux1 - sx] = p[uy0:uy1, ux0:ux1]
            o = np.dstack([np.asarray(Image.fromarray(pad[..., c]).resize((w * RES, h * RES), Image.LANCZOS)) for c in range(4)])
            al = np.clip(o[..., 3:], 0, 255)
            o[..., :3] = np.where(al > 1, o[..., :3] * 255 / np.maximum(al, 1), 0)
            o[..., 3:] = al
            sheet.paste(Image.fromarray(np.clip(o, 0, 255).astype(np.uint8), "RGBA"), ((i % cols) * w * RES, (i // cols) * h * RES))
        fn = "%s_%s.png" % (k, name)
        sheet.save(os.path.join(OUT, k, fn))
        a = {"file": fn, "frames": len(crops), "w": w, "h": h, "origin": [int(round(-x0 * sc)), int(round(-y0 * sc))],
             "fps": s["fps"], "loop": s.get("loop", False), "res": RES}
        if rows > 1: a["cols"] = cols
        if "phases" in s: a["phases"] = s["phases"]
        man["anims"][name] = a
        print(k, name, a)
    mp = os.path.join(OUT, k, k + ".json")
    if cfg.get("hero"):                              # héros : hauteur debout, pas d'entrée au catalogue des ennemis
        man = {"character": k, "standing_height": cfg["hero"], "anims": man["anims"]}
    json.dump(man, open(mp, "w"), indent=1)
    if cfg.get("hero"): return
    ep = os.path.join(OUT, "enemies.json"); en = json.load(open(ep)); i = man["anims"]["idle"]
    en[k] = {"file": "%s/%s" % (k, i["file"]), "w": i["w"], "h": i["h"], "origin": i["origin"]}
    json.dump(en, open(ep, "w"), indent=1)


def build_net(tmp):
    """filet ouvert en plein vol : sert de projectile"""
    r = frames("retiaire_3", [50], tmp, True)[0]
    r[300:, :670, 3] = 0
    r[:, :560, 3] = 0
    ys, xs = np.where(r[..., 3] > 40)
    im = Image.fromarray(np.clip(r[ys.min():ys.max() + 1, xs.min():xs.max() + 1], 0, 255).astype(np.uint8), "RGBA")
    im.resize((im.width // 2, im.height // 2), Image.LANCZOS).save(os.path.join(ROOT, "assets", "props", "net.png"))


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        for k in (sys.argv[1:] or CFG):
            build(k, CFG[k], tmp)
            if k == "net":
                build_net(tmp)
