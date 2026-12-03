let state, selected = null, targets = [], busy = false;

async function api(path, body) {
    const response = await fetch("/api/" + path, body ? {
        method: "POST",
        headers: { "Content-Type": "application/json", "X-Workshop": "1" },
        body: JSON.stringify(body)
    } : {});
    const value = await response.json();
    if (!response.ok) throw new Error(value.error);
    return value;
}

function draw() {
    const board = document.querySelector("#board");
    board.replaceChildren();
    for (let y = 0; y < 10; y++) {
        for (let x = 0; x < 9; x++) {
            const piece = state.board[y][x];
            const button = document.createElement("button");
            button.className = "cell" + (piece ? " piece " + (piece[0] === "r" ? "red" : "black") : "") +
                (selected && selected[0] === x && selected[1] === y ? " selected" : "") +
                (targets.some(target => target[0] === x && target[1] === y) ? " target" : "");
            button.style.left = x / 8 * 100 + "%";
            button.style.top = y / 9 * 100 + "%";
            button.textContent = piece ? state.names[piece] : "";
            button.setAttribute("aria-label", `${x},${y}${piece ? " " + state.names[piece] : " 空位"}`);
            button.dataset.x = x;
            button.dataset.y = y;
            button.disabled = busy;
            button.onclick = () => click(x, y);
            board.append(button);
        }
    }

    const side = state.turn === "r" ? "红方" : "黑方";
    document.querySelector("#status").textContent = state.winner ?
        (state.winner === "r" ? "红方" : "黑方") + "获胜" :
        `${side}走棋 · 已走 ${state.moves} 步${state.checked ? " · 将军！" : ""}`;
    board.setAttribute("aria-busy", String(busy));
}

function setBusy(value) {
    busy = value;
    document.querySelectorAll("#board button, .controls button")
        .forEach(button => { button.disabled = value; });
    document.querySelector("#board").setAttribute("aria-busy", String(value));
}

async function click(x, y) {
    if (busy) return;
    setBusy(true);
    try {
        document.querySelector("#error").textContent = "";
        if (selected && targets.some(target => target[0] === x && target[1] === y)) {
            state = await api("move", { start: selected, end: [x, y] });
            selected = null;
            targets = [];
        } else {
            selected = [x, y];
            targets = (await api("select", { start: selected })).moves;
        }
        draw();
    } catch (error) {
        document.querySelector("#error").textContent = error.message;
    } finally {
        setBusy(false);
    }
}

for (const action of ["undo", "reset"]) {
    document.querySelector("#" + action).onclick = async () => {
        if (busy) return;
        setBusy(true);
        try {
            state = await api(action, {});
            selected = null;
            targets = [];
            document.querySelector("#error").textContent = "";
            draw();
        } catch (error) {
            document.querySelector("#error").textContent = error.message;
        } finally {
            setBusy(false);
        }
    };
}

api("state").then(value => {
    state = value;
    draw();
}).catch(error => {
    document.querySelector("#error").textContent = error.message;
});
