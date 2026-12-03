# Stormfield

<a href="https://andydrewie.github.io/stormfield/"><img src="media/stormfield-cover.jpg" alt="A tornado touches down beyond a Kansas dirt road. Wind bends the wheat beneath a green wall cloud." width="100%"></a>

Watch a funnel touch down from the edge of a Kansas wheat field. Turn around and you can follow the same gust through the stalks behind you. Stormfield puts you inside four different storms, each drawn live in your browser.

**[Step onto the Kansas dirt road →](https://andydrewie.github.io/stormfield/)**

## Choose a storm

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="https://andydrewie.github.io/stormfield/"><img src="media/kansas.webp" alt="A dark funnel below the wall cloud, with a dirt road cutting through golden wheat"><br><strong>Prairie supercell</strong></a><br>
      <em>Central Kansas</em><br>
      Watch a wave pass through the wheat as dust gathers under the funnel.
    </td>
    <td width="50%" valign="top">
      <a href="https://andydrewie.github.io/stormfield/colorado/"><img src="media/colorado.webp" alt="A slender rope tornado twists over open ranchland in the last light"><br><strong>Sunset rope tornado</strong></a><br>
      <em>Colorado High Plains</em><br>
      Follow the sunlit edge of the rope down to a plume of copper dust.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="https://andydrewie.github.io/stormfield/florida/"><img src="media/florida.webp" alt="A pale waterspout meets a white ring of spray beyond the mangroves"><br><strong>Coastal waterspout</strong></a><br>
      <em>Florida Keys</em><br>
      From the mangrove shore, look for the ring of white spray where the funnel meets the water.
    </td>
    <td width="50%" valign="top">
      <a href="https://andydrewie.github.io/stormfield/oklahoma/"><img src="media/oklahoma.webp" alt="A broad tornado crosses the dim horizon beyond a sheltered farmhouse porch"><br><strong>Blue-hour wedge</strong></a><br>
      <em>Oklahoma wheat country</em><br>
      Wait on the porch for a flash inside the clouds to reveal the wedge through the rain.
    </td>
  </tr>
</table>

Drag to look through 360°. Pinch or scroll to zoom up to 3.5×. After five seconds without input, the camera begins following the storm again. Tap **Hide controls** for a clear view, or **Scenes** to change locations.

<details>
<summary><strong>How it works &amp; how to run it locally</strong></summary>

Each storm lives in a self-contained HTML file. WebGL shaders draw the clouds, condensation and terrain. The plants, dust and spray are generated in code. The cover and gallery above are stills from the running scenes.

From the repository root, serve the included pages with Python 3.

```sh
python3 -m http.server 8008 --directory docs
```

Open [localhost:8008](http://localhost:8008/). To change a scene, edit its files in `src/`, then rebuild and check its navigation.

```sh
python3 -B build.py
python3 -B tests/pages_paths.py
```

GitHub Pages serves the root of the `gh-pages` branch. For a release, publish the contents of the rebuilt `docs/` directory to that branch.

</details>
