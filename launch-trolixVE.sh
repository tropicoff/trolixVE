#!/bin/bash

APP_NAME="TrolixVE"
ISO_DIR="$HOME/iso-temp"
QEMU_CMD="qemu-system-x86_64"
RAM="2048"

if ! command -v zenity &>/dev/null; then
    echo "$APP_NAME nécessite Zenity. Installe-le avec : sudo apt install zenity"
    exit 1
fi

if ! $QEMU_CMD -display help | grep -q gtk; then
    zenity --error --title="$APP_NAME - Erreur" --text="QEMU ne supporte pas GTK.\nInstalle-le avec : sudo apt install qemu-system-gui"
    exit 1
fi

[ -e /dev/kvm ] && KVM_OPT="-enable-kvm" || KVM_OPT=""

launch_iso() {
    iso="$1"

    display_choice=$(zenity --list --title="Mode d'affichage" \
        --text="Choisissez le mode d'affichage pour : $iso" \
        --radiolist \
        --column="Choix" --column="Mode" \
        TRUE "Taille normale" \
        FALSE "Adapté à l'écran" \
        FALSE "Plein écran")

    case "$display_choice" in
        "Taille normale") DISPLAY_OPT="-display gtk,gl=on" ;;
        "Adapté à l'écran") DISPLAY_OPT="-display gtk,gl=on,zoom-to-fit=on" ;;
        "Plein écran") DISPLAY_OPT="-display gtk,gl=on,full-screen=on" ;;
        *) return ;;
    esac

    $QEMU_CMD -m "$RAM" $KVM_OPT -cdrom "$ISO_DIR/$iso" -boot d \
        -net nic -net user $DISPLAY_OPT -name "$APP_NAME - $iso" &
}

manage_sandbox() {
    while true; do
        sandbox_list=$(ps aux | grep "$QEMU_CMD" | grep -v grep | awk '{print $2 " | " $11}')

        if [ -z "$sandbox_list" ]; then
            zenity --info --title="$APP_NAME - Gestion" --text="Aucune sandbox active."
            return
        fi

        action=$(zenity --list --title="$APP_NAME - Gérer les sandbox" \
            --text="Choisissez une action :" \
            --column="Action" \
            "Arrêter une sandbox spécifique" \
            "Arrêter toutes les sandbox" \
            "Retour")

        case "$action" in
            "Arrêter une sandbox spécifique")
                selected=$(echo "$sandbox_list" | \
                    zenity --list --title="$APP_NAME - Sandbox actives" \
                    --column="PID | Commande" --height=400 --width=600)

                [ -z "$selected" ] && continue

                pid=$(echo "$selected" | cut -d' ' -f1)

                zenity --question --title="$APP_NAME - Confirmer" \
                    --text="Arrêter la sandbox sélectionnée (PID $pid) ?"

                [ $? -eq 0 ] && kill "$pid"
                ;;
            "Arrêter toutes les sandbox")
                                pids=$(ps aux | grep "$QEMU_CMD" | grep -v grep | awk '{print $2}')
                if [ -n "$pids" ]; then
                    echo "$pids" | xargs kill -9
                    zenity --info --title="$APP_NAME" --text="Toutes les sandbox ont été arrêtées."
                else
                    zenity --info --title="$APP_NAME" --text="Aucune sandbox à arrêter."
                fi
                ;;
            "Retour" | "")
                break
                ;;
        esac
    done
}


while true; do
    choice=$(zenity --list --title="$APP_NAME - Menu principal" \
        --text="Bienvenue dans $APP_NAME. Que souhaitez-vous faire ?" \
        --column="Action" --height=250 --width=400 \
        "Lancer une sandbox à partir d’un ISO" \
        "Gérer les sandbox en cours" \
        "Quitter")

    case "$choice" in
        "Lancer une sandbox à partir d’un ISO")
            iso_list=$(ls "$ISO_DIR"/*.iso 2>/dev/null | xargs -n1 basename)

            if [ -z "$iso_list" ]; then
                zenity --error --title="$APP_NAME - Aucun ISO" \
                    --text="Aucun fichier ISO trouvé dans :\n$ISO_DIR"
                continue
            fi

            selected_iso=$(echo "$iso_list" | zenity --list \
                --title="$APP_NAME - ISOs disponibles" \
                --column="Fichier ISO" --height=400 --width=500)

            [ -n "$selected_iso" ] && launch_iso "$selected_iso"
            ;;
        "Gérer les sandbox en cours")
            manage_sandbox
            ;;
        "Quitter" | "" )
            break
            ;;
    esac
done
