# Stormfield

Four interactive, procedurally rendered storm scenes. Drag to look around, pinch or scroll to zoom, or let the camera follow the storm.

## Set up GitHub Pages from a phone

1. Sign in to GitHub in Safari or Chrome and open the [new repository form](https://github.com/new?name=stormfield&visibility=public).
2. Select the account that will own the site. Choose **Public** and give the repository a name such as `stormfield`. Leave the template, README, `.gitignore`, and license options empty. This lets the first push bring over Stormfield’s existing history.
3. Tap **Create repository**. Copy the repository URL from the address bar. When you’re ready to transfer the project, give that URL to the person handling the push. The prepared branch is `main`.
4. After `main` and its `docs` folder appear in the repository, open **Settings → Pages**. On a narrow screen, **Settings** may be in the repository’s overflow menu.
5. Under **Build and deployment**, choose **Deploy from a branch**, then **main** and **/docs**. Tap **Save**.
6. When publication finishes, open **Visit site** in the Pages settings. A repository named `stormfield` under a personal account normally publishes at `https://USERNAME.github.io/stormfield/`. Open **Scenes** and tap another location to check the published navigation.

[GitHub’s publishing-source instructions](https://docs.github.com/en/pages/getting-started-with-github-pages/configuring-a-publishing-source-for-your-github-pages-site#publishing-from-a-branch)

## Build and update

Edit the scene sources in `src/`, then run the following from the repository root with Python 3.

```sh
python3 -B build.py
python3 -B tests/pages_paths.py
```

Commit the edited sources and rebuilt `docs/` files together. GitHub Pages serves the contents of `docs/`. The scene picker and its preview images use relative URLs so the repository can have any name.

## Restore the transfer bundle

The `stormfield-github.bundle` download contains the complete `main` history. To restore it on a machine with Git, run this in the folder containing the download.

```sh
git clone --branch main stormfield-github.bundle stormfield
```

To transfer that clone to an empty GitHub repository, replace `OWNER/REPO` with its actual owner and name. The GitHub account used to push needs write access to the destination.

```sh
cd stormfield
git remote set-url origin https://github.com/OWNER/REPO.git
git push -u origin main
```
